---
name: blog-post
description: Write an SEO blog post that leads readers to the user's product, sourced from verified web research. Use for "blog post about X" or content marketing for the user's products.
disable-model-invocation: true
---

# Blog post

The post is a useful article first and a sales page second. A reader who finishes it should know something specific they did not know before, trust where it came from, and see why the product solves the problem the article described.

## 1. Brief

Collect:

- Topic and the reader it is for.
- Product: name, product page URL, the problem it solves, and price or offer if public.
- Candidate keywords: the user's, or two to five phrases a reader would type into Google for this problem.
- CTA: the one action the reader should take (buy, start trial, book demo) and its URL.
- Length. Default 1200 to 1800 words.
- Experience: what the user has done with the product or in the field that the post may tell in first person. "None" is a valid value.

Fetch the product page with WebFetch. Product claims in the post come from that page or from the user, nothing else.

Done when every field above has a value. Ask the user once for anything missing, in a single message, then continue.

## 2. Keyword

Pull Google Search Console and Google Trends data for the candidates, following [`references/keyword-data.md`](references/keyword-data.md). Choose the primary keyword from what the site already gets impressions for, what is rising or stable in Trends, and what matches the product's problem. Collect secondary keywords from related queries.

Done when you have one primary keyword, three to six secondary keywords, a one-line reason for the choice, and a cannibalization check against the site's existing pages (Search Console, or the `site:` search fallback in the reference). Report the choice and reason to the user, then continue.

## 3. Research

Search with WebSearch, then open every candidate source with WebFetch and read the passage you plan to use. Follow [`references/sources.md`](references/sources.md) for which sources qualify.

While searching the primary keyword, record:

- What the top results cover, and what they skip or get wrong. The gap is the post's angle.
- The questions people ask about the topic (related searches, "People also ask" style questions, forum threads used only as a list of questions).

Keep a research log in the scratchpad: for each fact, the claim, the exact source URL, the publisher, and the date.

Done when every fact, number, and quote you intend to use sits in the log with a fetched, qualifying source, and you have a stated angle.

## 4. Outline

Read [`references/seo.md`](references/seo.md) now. The outline and draft aim at its checks, and step 7 audits them.

- Title with the primary keyword near the front.
- An opening that names the reader's problem in concrete terms within the first two sentences.
- H2 sections that answer the reader's real questions, in the order they would ask them.
- The section where the product enters, placed after the problem is fully explained.
- An FAQ section when `seo.md` calls for one.

Done when each H2 has one-line notes on what it says and which log entries back it.

## 5. Draft

Write in a practitioner's voice. First-person experience comes only from the brief's Experience field.

- Specifics over generalities: numbers, named tools, real examples, concrete steps.
- A clear opinion, stated plainly. Where reputable sources disagree, say so and say which you find stronger and why.
- Short paragraphs, varied sentence length, second person ("you") toward the reader.
- The product appears as the answer to the problem the post already explained: one or two natural mentions in the body, one clear CTA near the end. Describe what it does with the mechanism and numbers from the product page.
- End on the CTA or a concrete next step for the reader.

Done when the draft covers every outline section at the target length.

## 6. Unslop

Cut these blog-specific openers and closers: "In today's fast-paced world", "Whether you're a beginner or a pro", "In conclusion", "Let's dive in", "game-changer", "unlock", "elevate", "seamless", "revolutionize".

Done when a full read finds none of the patterns.

## 7. SEO and source audit

Run every check in `references/seo.md`. Then re-fetch every link in the post and confirm it loads and still supports the sentence it is attached to. Rewrite or delete any sentence whose source fails.

Done when every SEO check passes and every link is confirmed.

## 8. Output

Write the post to `blog/<slug>.md` in the current directory unless the user named another path:

```markdown
---
title: "<title>"
meta_description: "<meta description>"
slug: "<primary-keyword-as-slug>"
primary_keyword: "<keyword>"
secondary_keywords: ["<...>"]
date: "<YYYY-MM-DD>"
---

# <H1, may be longer than the title>

<post body>

## Sources

1. [<Title>](<url>), <Publisher>, <date>
```

Report to the user: the file path, word count, the angle in one sentence, and any claim you dropped because no qualifying source supported it.
