#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PYTHON_BIN="${PYTHON_BIN:-}"

if [ -z "$PYTHON_BIN" ]; then
  if [ -x "$REPO_ROOT/venv/bin/python" ]; then
    PYTHON_BIN="$REPO_ROOT/venv/bin/python"
  elif [ -x "$REPO_ROOT/.venv/bin/python" ]; then
    PYTHON_BIN="$REPO_ROOT/.venv/bin/python"
  else
    PYTHON_BIN="python3"
  fi
fi

resolve_path() {
  local path="$1"
  if [ -f "$path" ]; then
    printf '%s\n' "$path"
  elif [ -f "$SCRIPT_DIR/$path" ]; then
    printf '%s\n' "$SCRIPT_DIR/$path"
  elif [ -f "$REPO_ROOT/$path" ]; then
    printf '%s\n' "$REPO_ROOT/$path"
  else
    printf '%s\n' "$path"
  fi
}

if [ -z "${GOOGLE_APPLICATION_CREDENTIALS:-}" ]; then
  if [ -f "$SCRIPT_DIR/firebase-key.json" ]; then
    export GOOGLE_APPLICATION_CREDENTIALS="$SCRIPT_DIR/firebase-key.json"
  else
    echo "ERROR: Set GOOGLE_APPLICATION_CREDENTIALS to your service account JSON file."
    exit 1
  fi
fi

GOOGLE_APPLICATION_CREDENTIALS="$(resolve_path "$GOOGLE_APPLICATION_CREDENTIALS")"
export GOOGLE_APPLICATION_CREDENTIALS

PROJECT_ID="${PROJECT_ID:-}"
if [ -z "$PROJECT_ID" ] && command -v gcloud >/dev/null 2>&1; then
  PROJECT_ID="$(gcloud config get-value project 2>/dev/null || echo '')"
fi
if [ -z "$PROJECT_ID" ]; then
  PROJECT_ID="$(
    "$PYTHON_BIN" - <<'PY'
import json
import os

try:
    with open(os.environ['GOOGLE_APPLICATION_CREDENTIALS'], encoding='utf-8') as f:
        print(json.load(f).get('project_id', ''))
except Exception:
    print('')
PY
  )"
fi
if [ -z "$PROJECT_ID" ]; then
  echo "ERROR: Set PROJECT_ID or configure gcloud project."
  exit 1
fi
export PROJECT_ID

LESSONS_FILE="$(resolve_path "${1:-all_lessons.json}")"
if [ "$#" -eq 0 ]; then
  QUIZZES_FILE="$(resolve_path "all_quizzes.json")"
elif [ "$#" -ge 2 ]; then
  QUIZZES_FILE="$(resolve_path "$2")"
else
  QUIZZES_FILE=""
fi
export LESSONS_FILE QUIZZES_FILE

if [ ! -f "$LESSONS_FILE" ]; then
  echo "ERROR: lessons file not found: $LESSONS_FILE"
  exit 1
fi

if [ -n "$QUIZZES_FILE" ] && [ ! -f "$QUIZZES_FILE" ]; then
  echo "ERROR: quizzes file not found: $QUIZZES_FILE"
  exit 1
fi

"$PYTHON_BIN" - <<'PY'
import json
import os
import sys

try:
    from firebase_admin import credentials, firestore, initialize_app
except ModuleNotFoundError:
    raise SystemExit(
        'ERROR: Missing Python package firebase-admin.\n'
        'Install it with: python3 -m pip install firebase-admin\n'
        'Or run with the repo virtualenv: PYTHON_BIN=../venv/bin/python ./upload_lessons.sh sql_lessons.json'
    )

PROJECT_ID = os.environ['PROJECT_ID']
LESSONS_FILE = os.environ['LESSONS_FILE']
QUIZZES_FILE = os.environ['QUIZZES_FILE']

cred = credentials.Certificate(os.environ['GOOGLE_APPLICATION_CREDENTIALS'])
initialize_app(cred, {'projectId': PROJECT_ID})
client = firestore.client()

with open(LESSONS_FILE, 'r', encoding='utf-8') as f:
    lessons = json.load(f)

if QUIZZES_FILE:
    with open(QUIZZES_FILE, 'r', encoding='utf-8') as f:
        quizzes = json.load(f)
else:
    quizzes = []

print(f'Uploading {len(lessons)} lesson(s) into lessons/')
for lesson in lessons:
    lesson_id = lesson.get('lessonId')
    if not lesson_id:
        raise SystemExit('Each lesson object must include lessonId')
    data = {k: v for k, v in lesson.items() if k != 'lessonId'}
    client.collection('lessons').document(lesson_id).set(data)
    print(f'  uploaded lesson: {lesson_id}')

if quizzes:
    print(f'Uploading {len(quizzes)} quiz(es) into quizzes/')
    for quiz in quizzes:
        quiz_id = quiz.get('quizId')
        if not quiz_id:
            raise SystemExit('Each quiz object must include quizId')
        data = {k: v for k, v in quiz.items() if k != 'quizId'}
        if 'question' not in data and data.get('description'):
            data['question'] = data['description']
        data['options'] = [
            {
                **option,
                'id': option.get('id') or option.get('optionId') or '',
            }
            for option in data.get('options', [])
        ]
        client.collection('quizzes').document(quiz_id).set(data)
        print(f'  uploaded quiz: {quiz_id}')
else:
    print('No quizzes file provided; skipped quizzes upload.')

print('Upload complete.')
PY
