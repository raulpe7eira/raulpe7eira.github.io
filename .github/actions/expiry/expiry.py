"""Expiry dates of a site: domain registration, TLS certificate and security.txt.

Usage: python3 expiry.py DOMAIN [HOST]
  DOMAIN  registered domain, e.g. example.com.br
  HOST    host serving the site (default www.DOMAIN)

Thresholds come from the environment (days): DOMAIN_DAYS (default 60), TLS_DAYS (25),
SECURITY_TXT_DAYS (45). TLS_RENEWED_BY (default Cloudflare) names who renews the certificate, and
SECURITY_TXT_FIX (default: Cloudflare's security.txt setting) says how to move Expires. Prints a
Markdown table (appended to $GITHUB_STEP_SUMMARY when set) and GitHub annotations; exits 1 when
any check fails.

- Domain: the "expiration" event of the registry's RDAP record (rdap.registro.br for .br, the
  IANA bootstrap through rdap.org for the rest), in Brasília time for .br, as Registro.br shows
  it. Renew it before DOMAIN_DAYS.
- TLS: the certificate HOST serves. Its host renews it by itself (Cloudflare about 30 days
  ahead), so one inside TLS_DAYS means the renewal is stuck.
- security.txt: its Expires (RFC 9116), on HOST. Fails when it is inside SECURITY_TXT_DAYS or
  more than a year ahead (the RFC recommends less than a year). A site without security.txt only
  gets a notice.
Standard library only.
"""

import datetime as dt
import json
import os
import socket
import ssl
import sys
import urllib.error
import urllib.request

UTC = dt.timezone.utc
# Registro.br shows dates in Brasília time (UTC-3, no daylight saving since 2019): a domain
# registered after 21:00 expires on the next day in UTC. .br dates are shown and compared in it.
BRT = dt.timezone(dt.timedelta(hours=-3))
NOW = dt.datetime.now(UTC)
UA = "site-expiry-check"
TIMEOUT = 20


def get(url, accept="*/*"):
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": accept})
    with urllib.request.urlopen(req, timeout=TIMEOUT) as r:
        return r.read().decode("utf-8", "replace")


def parse_date(s):
    s = s.strip().replace("Z", "+00:00")
    d = dt.datetime.fromisoformat(s)
    return d if d.tzinfo else d.replace(tzinfo=UTC)


def domain_expiry(domain):
    base = "https://rdap.registro.br" if domain.endswith(".br") else "https://rdap.org"
    data = json.loads(get(f"{base}/domain/{domain}", "application/rdap+json"))
    for e in data.get("events", []):
        if e.get("eventAction") == "expiration":
            when = parse_date(e["eventDate"])
            return when.astimezone(BRT) if domain.endswith(".br") else when
    raise ValueError("no expiration event in the RDAP record")


def tls_expiry(host):
    ctx = ssl.create_default_context()
    with socket.create_connection((host, 443), timeout=TIMEOUT) as sock:
        with ctx.wrap_socket(sock, server_hostname=host) as tls:
            not_after = tls.getpeercert()["notAfter"]
    return dt.datetime.fromtimestamp(ssl.cert_time_to_seconds(not_after), UTC)


def security_txt_expiry(host):
    try:
        text = get(f"https://{host}/.well-known/security.txt", "text/plain")
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise
    for line in text.splitlines():
        key, _, value = line.partition(":")
        if key.strip().lower() == "expires":
            return parse_date(value)
    raise ValueError("security.txt has no Expires field")


def days(d):
    # Calendar days, in the date's own time zone (the one shown), so two rows with the same date
    # show the same count whatever the hour of the run or of the expiry.
    return (d.date() - NOW.astimezone(d.tzinfo).date()).days


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    domain = sys.argv[1].strip().lower()
    host = (sys.argv[2] if len(sys.argv) > 2 and sys.argv[2].strip() else f"www.{domain}").lower()
    limit = {
        "domain": int(os.environ.get("DOMAIN_DAYS") or 60),
        "tls": int(os.environ.get("TLS_DAYS") or 25),
        "sec": int(os.environ.get("SECURITY_TXT_DAYS") or 45),
    }
    renewed_by = os.environ.get("TLS_RENEWED_BY") or "Cloudflare"
    security_txt_fix = (os.environ.get("SECURITY_TXT_FIX")
                        or "Update Expires in Cloudflare → Security → Settings → security.txt")
    rows, errors, notices = [], [], []

    def row(name, when, status, note):
        rows.append(f"| {name} | {when:%Y-%m-%d} | {days(when)} | {status} | {note} |")

    dom = None
    try:
        dom = domain_expiry(domain)
        ok = days(dom) >= limit["domain"]
        row(f"Domain `{domain}`", dom, "OK" if ok else "FAIL",
            f"renew at the registrar (alert under {limit['domain']} days)")
        if not ok:
            errors.append(f"domain {domain} expires {dom:%Y-%m-%d} ({days(dom)} days): renew it")
    except Exception as e:  # noqa: BLE001 - every failure is reported, not raised
        errors.append(f"domain {domain}: could not read its expiry date ({e})")

    try:
        cert = tls_expiry(host)
        ok = days(cert) >= limit["tls"]
        row(f"TLS `{host}`", cert, "OK" if ok else "FAIL",
            f"renewed by {renewed_by} (alert under {limit['tls']} days)")
        if not ok:
            errors.append(f"TLS certificate of {host} expires {cert:%Y-%m-%d} ({days(cert)} days): "
                          "renewal looks stuck")
    except Exception as e:  # noqa: BLE001
        errors.append(f"TLS {host}: could not read the certificate ({e})")

    try:
        sec = security_txt_expiry(host)
        if sec is None:
            notices.append(f"no security.txt on {host}")
        else:
            problems = []
            if days(sec) < limit["sec"]:
                problems.append(f"expires in {days(sec)} days")
            if days(sec) > 366:
                problems.append("more than a year ahead (RFC 9116)")
            row("security.txt `Expires`", sec, "FAIL" if problems else "OK",
                "; ".join(problems) or f"alert under {limit['sec']} days")
            if problems:
                errors.append(f"security.txt of {host}: {'; '.join(problems)}. {security_txt_fix}")
    except Exception as e:  # noqa: BLE001
        errors.append(f"security.txt {host}: could not read it ({e})")

    out = ["| Check | Expires | Days left | Status | Note |", "|---|---|---|---|---|", *rows]
    items = [f"- {n}" for n in notices] + [f"- **{e}**" for e in errors]
    report = "\n".join(out) + "\n" + ("\n" + "\n".join(items) + "\n" if items else "")
    print(report)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(f"### Expiry dates: {domain}\n\n{report}")
    if os.environ.get("GITHUB_ACTIONS"):
        for n in notices:
            print(f"::notice::{n}")
        for e in errors:
            print(f"::error::{e}")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
