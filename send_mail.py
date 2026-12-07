import os
import sys
import ssl
import smtplib
from email.message import EmailMessage

if len(sys.argv) != 3:
    print("Usage: python3 send_mail.py 'Subject' 'Message'")
    sys.exit(1)

required = [
    "SMTP_HOST", "SMTP_PORT", "SMTP_USER",
    "SMTP_APP_PASSWORD", "MAIL_FROM", "MAIL_TO"
]

for key in required:
    if not os.getenv(key):
        raise ValueError(f"Missing environment variable: {key}")

msg = EmailMessage()
msg["Subject"] = sys.argv[1]
msg["From"] = os.environ["MAIL_FROM"]
msg["To"] = os.environ["MAIL_TO"]
msg.set_content(sys.argv[2])

try:
    context = ssl.create_default_context()

    with smtplib.SMTP(
        os.environ["SMTP_HOST"],
        int(os.environ["SMTP_PORT"])
    ) as server:
        server.starttls(context=context)
        server.login(
            os.environ["SMTP_USER"],
            os.environ["SMTP_APP_PASSWORD"]
        )
        server.send_message(msg)

    print("Email sent successfully.")

except Exception as error:
    print(f"Email failed: {error}", file=sys.stderr)
    sys.exit(1)
