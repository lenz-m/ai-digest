"""Send one short test email with the real SMTP settings, and nothing else.

Proves the credentials, From/To and the route to smtp.mail.me.com from a new
machine without spending a digest run (no fetch, no API calls, no seen-set).
In the home server's container:  container-start.sh smtp-test

Uses send.send_message, so it exercises the same TLS setup and retry policy
as a real run. Exit 0 = iCloud accepted the message; 1 = it did not.
"""
from __future__ import annotations

import os
import socket
import sys
from datetime import datetime
from email.message import EmailMessage
from email.utils import formatdate, make_msgid

from pipeline.config import CONFIG
from pipeline.email_build import parse_addrs
from pipeline.send import SendError, send_message


def main() -> int:
    to_addrs = parse_addrs(CONFIG.digest_to)
    from_addr = CONFIG.digest_from or os.environ.get("SMTP_USERNAME", "")
    if not to_addrs or not from_addr:
        print("smtp-test: AI_DIGEST_TO and AI_DIGEST_FROM (or SMTP_USERNAME) must be set in .env")
        return 1

    msg = EmailMessage()
    msg["Subject"] = "AI Digest — SMTP test"
    msg["From"] = from_addr
    msg["To"] = ", ".join(to_addrs)
    msg["Date"] = formatdate(localtime=True)
    msg["Message-ID"] = make_msgid(domain="ai-digest.invalid")
    msg.set_content(
        f"Test email from ai-digest on {socket.gethostname()} at "
        f"{datetime.now():%Y-%m-%d %H:%M %Z}.\n\n"
        "If you can read this, the server can send the weekly digest.\n"
    )
    try:
        send_message(msg)
    except SendError as exc:
        print(f"smtp-test: FAILED: {exc}")
        return 1
    print(f"smtp-test: OK, accepted by {CONFIG.smtp_host} for {len(to_addrs)} recipient(s).")
    print("Not in Mail.app? Check icloud.com in a browser, and Junk there (CLAUDE.md, Email delivery).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
