# Keyword data

Both sources run through Composio. Start with `COMPOSIO_SEARCH_TOOLS` (session `{generate_id: true}`) to load the schemas and confirm the connections, then call the tools with `COMPOSIO_MULTI_EXECUTE_TOOL`. If a source fails or is out of quota, continue without it and tell the user which data is missing.

## Google Search Console: what the site already ranks for

1. `GOOGLE_SEARCH_CONSOLE_LIST_SITES`. Pick the property for the product's domain and use its `siteUrl` string exactly as returned. Prefer the `sc-domain:` property when both exist.
2. `GOOGLE_SEARCH_CONSOLE_SEARCH_ANALYTICS_QUERY` for the last 90 days, ending 3 days ago (the data lags), with `dimensions: ["query", "page"]` and `row_limit: 500`.

Read the result for:

- **Opportunities.** Queries related to the topic with impressions and an average position of 8 to 40. Google already connects the site to these queries, and a focused post can move them onto page one.
- **Cannibalization.** An existing page that already ranks for the candidate keyword. Then tell the user and suggest either updating that page or choosing a different angle for the new post, so two pages don't compete for the same query.
- **Wording.** The exact phrases searchers use. Prefer them over the product's internal terms.

A missing `rows` field means no data, not an error. A new site has few rows, so lean on Trends.

When Search Console has no property for the domain or fails, check cannibalization with WebSearch `site:<domain> <keyword>` instead.

## Google Trends: is the topic worth writing about

Primary: `SERPAPI_TRENDS_SEARCH`. It answers in one call. Use `data_type: "TIMESERIES"` with up to 5 comma-separated keywords, then `"RELATED_QUERIES"` with the chosen keyword.

Fallback: DataForSEO, which runs as a background task.

1. `DATAFORSEO_CREATE_KEYWORDS_DATA_GOOGLE_TRENDS_EXPLORE_TASK` with up to 5 candidate keywords in one task, `type: "web"`, `time_range: "past_5_years"`, `item_types: ["google_trends_graph", "google_trends_queries_list"]`. Add `location_name` when the product targets one country.
2. `DATAFORSEO_GET_KW_GOOGLE_TRENDS_EXPLORE_TASK_BY_ID` with the returned task id. Status `40601 Task Handed` means it is still processing. Create the task first, do the Search Console work, then check. Check up to three times within step 2. If it is still processing, choose the keyword without Trends and tell the user.

Read the result for:

- **Direction.** Rising, flat, or falling over 5 years. Avoid a falling keyword unless the user insists.
- **Seasonality.** Peaks in certain months. Mention them to the user as a publishing-date hint.
- **Comparison.** Values are relative 0 to 100 within one request, so only compare keywords that were in the same task. They are not search volumes, and the post never cites them as volumes.
- **Related and rising queries.** Use them for secondary keywords, H2s, and FAQ questions.
