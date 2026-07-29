#!/usr/bin/env python3
"""Send an FCM HTTP v1 notification using a Google service account JSON."""
import json
import sys
from pathlib import Path

import requests
from google.auth.transport.requests import Request
from google.oauth2 import service_account


def get_access_token(service_account_file: Path) -> str:
    scopes = ["https://www.googleapis.com/auth/firebase.messaging"]
    credentials = service_account.Credentials.from_service_account_file(
        service_account_file,
        scopes=scopes,
    )
    credentials.refresh(Request())
    return credentials.token


def send_fcm(project_id: str, token: str, title: str, body: str, service_account_file: Path) -> None:
    access_token = get_access_token(service_account_file)
    url = f"https://fcm.googleapis.com/v1/projects/{project_id}/messages:send"
    payload = {
        "message": {
            "token": token,
            "notification": {
                "title": title,
                "body": body,
            },
            "data": {
                "payload": "test",
            },
        }
    }
    headers = {
        "Authorization": f"Bearer {access_token}",
        "Content-Type": "application/json; UTF-8",
    }
    response = requests.post(url, headers=headers, json=payload)
    response.raise_for_status()
    print(response.json())


def main() -> None:
    if len(sys.argv) != 6:
        print(
            "Usage: python tools/send_fcm_v1.py <project_id> <service_account.json> <device_token> <title> <body>"
        )
        sys.exit(1)

    project_id = sys.argv[1]
    service_account_file = Path(sys.argv[2])
    device_token = sys.argv[3]
    title = sys.argv[4]
    body = sys.argv[5]

    if not service_account_file.exists():
        print(f"Service account file not found: {service_account_file}")
        sys.exit(1)

    send_fcm(project_id, device_token, title, body, service_account_file)


if __name__ == "__main__":
    main()
