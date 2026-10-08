"""Validate the shipped reading bank and, optionally, its Release APK assets."""

import argparse
import collections
import hashlib
import json
import pathlib
import re
import urllib.parse
import zipfile


ROOT = pathlib.Path(__file__).resolve().parents[1]
CATEGORIES = (
    "nutrition", "balanced_diet", "weight_management", "keto", "fasting",
    "hydration", "food_safety", "metabolic_health", "exercise",
    "muscle_strength", "recovery", "sleep", "heart_health", "digestive_health",
    "bone_health", "conditions",
)
BANKS = [
    f"assets/data/library_{kind}_{bank}.json"
    for kind in ("articles", "sources")
    for bank in ("nutrition", "wellbeing")
]


def read_json(relative):
    return json.loads((ROOT / relative).read_text(encoding="utf-8"))


def words(text):
    return len(text.split())


def normalize(text):
    table = str.maketrans("يكىةآأإؤئ", "یکیهاااوی")
    text = re.sub(r"[\u0640\u064b-\u0652\u0670\u200b-\u200f]", "", text)
    return " ".join(text.translate(table).split()).casefold()


def canonical_url(url):
    uri = urllib.parse.urlsplit(url)
    assert uri.scheme == "https" and uri.hostname and not uri.username, url
    host = uri.hostname.removeprefix("www.")
    return urllib.parse.urlunsplit(("https", host, uri.path.rstrip("/"), uri.query, ""))


def validate(apk=None):
    articles = read_json(BANKS[0]) + read_json(BANKS[1])
    source_list = read_json(BANKS[2]) + read_json(BANKS[3])
    assert len(articles) == 400, f"Expected 400 articles, found {len(articles)}"
    assert {a["id"] for a in articles} == {
        f"article_{number:03d}" for number in range(1, 401)
    }, "Incomplete or duplicate article IDs"
    counts = collections.Counter(a["category"] for a in articles)
    assert counts == collections.Counter({category: 25 for category in CATEGORIES})
    sources = {s["id"]: s for s in source_list}
    assert len(sources) == len(source_list), "Duplicate source IDs"
    budgets = collections.Counter()
    source_titles = collections.defaultdict(set)
    for source in source_list:
        url = canonical_url(source["url"])
        assert source["titleFa"].strip(), source["id"]
        source_titles[url].add(source["titleFa"])
    for key in ("title", "body"):
        assert len({normalize(a[key]) for a in articles}) == 400, f"Repeated {key}"
    body_lengths = []
    for article in articles:
        text_fields = [article[key] for key in ("title", "summary", "body", "takeaway")]
        assert all(isinstance(t, str) and t.strip() for t in text_fields), article["id"]
        assert all("\ufffd" not in t and re.search(r"[\u0620-\u06ff]", t) for t in text_fields)
        length = words(article["body"])
        assert 25 <= length <= 90, (article["id"], length)
        assert len(article["body"].split("\n\n")) == 2, article["id"]
        body_lengths.append(length)
        references = article["sourceIds"]
        assert references and len(references) == len(set(references)), article["id"]
        urls = {canonical_url(sources[ref]["url"]) for ref in references}
        for url in urls:
            budgets[url] += sum(words(t) for t in text_fields)
    # Include earlier welcome tips if a future edit shares a source page.
    welcome_sources = {s["id"]: s for s in read_json("assets/data/welcome_tip_sources.json")}
    overlap = set()
    for tip in read_json("assets/data/welcome_science_tips.json"):
        source = welcome_sources[tip["sourceId"]]
        url = canonical_url(source["url"])
        if url in budgets:
            overlap.add(url)
            budgets[url] += words(tip["text"])
            source_titles[url].add(source["titleFa"])
    for url, titles in source_titles.items():
        budgets[url] += sum(words(title) for title in titles)
    oversized = {url: count for url, count in budgets.items() if count > 200}
    assert not oversized, f"Source-derived word limit exceeded: {oversized}"
    hashes = {
        path: hashlib.sha256((ROOT / path).read_bytes()).hexdigest() for path in BANKS
    }
    if apk:
        with zipfile.ZipFile(apk) as archive:
            for relative, expected in hashes.items():
                contents = archive.read(f"assets/flutter_assets/{relative}")
                assert hashlib.sha256(contents).hexdigest() == expected, relative
    return {
        "articles": len(articles), "categories": dict(counts),
        "sources": len(source_list), "distinctSourcePages": len(budgets),
        "sourceHosts": sorted({urllib.parse.urlsplit(s["url"]).hostname for s in source_list}),
        "bodyWords": {"minimum": min(body_lengths), "maximum": max(body_lengths)},
        "maxWordsPerSourceIncludingTitles": max(budgets.values()),
        "welcomeSourceOverlap": len(overlap), "sha256": hashes,
        "releaseAssetsMatch": bool(apk),
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apk", type=pathlib.Path)
    parser.add_argument("--report", type=pathlib.Path)
    args = parser.parse_args()
    report = validate(args.apk)
    output = json.dumps(report, ensure_ascii=False, indent=2)
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(output + "\n", encoding="utf-8")
    print(output)
