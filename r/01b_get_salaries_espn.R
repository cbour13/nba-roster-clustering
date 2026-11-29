# 01b_get_salaries_espn.R
# Phase 2: get data (second Phase 2 script; see docs/decisions.md)
#
# Scrapes ESPN's NBA salary table for 2025-26, all pages, and saves it as
# scraped to data/raw/salaries_2025_26_espn.csv.
#
# "As scraped" means every row of ESPN's table, in page order, including the
# header row (RK, NAME, TEAM, SALARY) that ESPN repeats inside the table.
# Every value is kept as text exactly as shown, e.g. "Stephen Curry, G" and
# "$59,606,817". The file's first line is the table's first header row.
# Nothing is cleaned, filtered or merged here; that is Phase 3.

base_url     <- "https://www.espn.com/nba/salaries/_/year/2026"
season_label <- "2025-2026"
out          <- "data/raw/salaries_2025_26_espn.csv"

get_page <- function(url) {
  resp <- httr2::request(url) |>
    httr2::req_user_agent("Mozilla/5.0") |>
    httr2::req_timeout(60) |>
    httr2::req_perform()
  page <- httr2::resp_body_html(resp)

  # Make sure ESPN is showing the 2025-26 view, not another season.
  selected <- rvest::html_text2(rvest::html_elements(page, "option[selected]"))
  if (!season_label %in% selected) {
    stop("ESPN page is not set to ", season_label, ": ", url)
  }
  page
}

get_table <- function(page, url) {
  tbl <- rvest::html_element(page, "table.tablehead")
  if (inherits(tbl, "xml_missing")) stop("No salary table found on ", url)
  rvest::html_table(tbl, header = FALSE, convert = FALSE)
}

dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

# Page 1 also tells us how many pages there are ("1 of N").
first <- get_page(base_url)
page_text <- rvest::html_text2(rvest::html_element(first, ".page-numbers"))
n_pages <- as.integer(sub(".*of\\s+(\\d+).*", "\\1", page_text))
if (is.na(n_pages)) stop("Could not read the number of pages from ESPN.")
message("ESPN 2025-26 salaries: ", n_pages, " pages")

tables <- vector("list", n_pages)
tables[[1]] <- get_table(first, base_url)
message("  page 1: ", nrow(tables[[1]]), " table rows")

for (p in seq_len(n_pages)[-1]) {
  Sys.sleep(1) # pause between requests to ESPN
  url <- paste0(base_url, "/page/", p)
  tables[[p]] <- get_table(get_page(url), url)
  message("  page ", p, ": ", nrow(tables[[p]]), " table rows")
}

all_rows <- do.call(rbind, tables)

# The table's first row should be ESPN's header; stop if the layout changed.
if (!identical(unname(unlist(all_rows[1, ])), c("RK", "NAME", "TEAM", "SALARY"))) {
  stop("ESPN's table does not start with the expected header row.")
}

utils::write.table(all_rows, out, sep = ",", row.names = FALSE,
                   col.names = FALSE, qmethod = "double",
                   fileEncoding = "UTF-8")
message("Saved ", out, " (", nrow(all_rows), " table rows)")
