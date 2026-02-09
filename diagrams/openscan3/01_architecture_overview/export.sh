#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR_ARG="${1:-${SCRIPT_DIR}}"
DIR_PATH="$(cd "${DIR_ARG}" && pwd)"

REPO_ROOT="${DIR_PATH}"
if command -v git >/dev/null 2>&1; then
	if REPO_CANDIDATE=$(cd "${DIR_PATH}" && git rev-parse --show-toplevel 2>/dev/null); then
		REPO_ROOT="${REPO_CANDIDATE}"
	fi
fi

DEFAULT_OUTPUT_DIR="${REPO_ROOT}/export"
OUTPUT_DIR="${2:-${DEFAULT_OUTPUT_DIR}}"
BASENAME="${3:-$(basename "${DIR_PATH}")}"

PDF_NAME="${BASENAME}.pdf"
JPG_NAME="${BASENAME}.jpg"

if [[ ! -f "${DIR_PATH}/main.tex" ]]; then
	echo "main.tex not found in ${DIR_PATH}" >&2
	exit 1
fi

mkdir -p "${OUTPUT_DIR}"

pushd "${DIR_PATH}" >/dev/null

cat > .diagram_export_overrides.tex <<'EOF'
\renewcommand{\DiagramHideLinks}{true}
EOF

if command -v latexmk >/dev/null 2>&1; then
	latexmk -pdf -silent main.tex
else
	pdflatex -interaction=nonstopmode -halt-on-error main.tex
fi

cp main.pdf "${OUTPUT_DIR}/${PDF_NAME}"

jpg_generated=false
if command -v magick >/dev/null 2>&1; then
	if magick -density 300 "${OUTPUT_DIR}/${PDF_NAME}" -quality 95 "${OUTPUT_DIR}/${JPG_NAME}" 2>/tmp/export_magick.err; then
		jpg_generated=true
	else
		echo "magick failed, falling back to convert/pdftoppm" >&2
		cat /tmp/export_magick.err >&2 || true
	fi
fi

if [[ "${jpg_generated}" == false ]] && command -v convert >/dev/null 2>&1; then
	if convert -density 300 "${OUTPUT_DIR}/${PDF_NAME}" -quality 95 "${OUTPUT_DIR}/${JPG_NAME}" 2>/tmp/export_convert.err; then
		jpg_generated=true
	else
		echo "convert failed, falling back to pdftoppm" >&2
		cat /tmp/export_convert.err >&2 || true
	fi
fi

if [[ "${jpg_generated}" == false ]] && command -v pdftoppm >/dev/null 2>&1; then
	TEMP_PREFIX="$(mktemp -u "${OUTPUT_DIR}/${BASENAME}_tmpXXXX")"
	if pdftoppm -jpeg -r 300 "${OUTPUT_DIR}/${PDF_NAME}" "${TEMP_PREFIX}" >/tmp/export_pdftoppm.log 2>&1; then
		if [[ -f "${TEMP_PREFIX}-1.jpg" ]]; then
			mv "${TEMP_PREFIX}-1.jpg" "${OUTPUT_DIR}/${JPG_NAME}"
			rm -f "${TEMP_PREFIX}"-*.jpg >/dev/null 2>&1 || true
			jpg_generated=true
		fi
	else
		echo "pdftoppm failed; see /tmp/export_pdftoppm.log" >&2
	fi
fi

rm -f /tmp/export_magick.err /tmp/export_convert.err /tmp/export_pdftoppm.log >/dev/null 2>&1 || true

rm -f .diagram_export_overrides.tex >/dev/null 2>&1 || true

if command -v latexmk >/dev/null 2>&1; then
	latexmk -c >/dev/null
else
	rm -f main.aux main.log main.out main.toc >/dev/null 2>&1 || true
fi

popd >/dev/null

echo "Exported PDF to ${OUTPUT_DIR}/${PDF_NAME}"
if [[ -f "${OUTPUT_DIR}/${JPG_NAME}" ]]; then
	echo "Exported JPG to ${OUTPUT_DIR}/${JPG_NAME}"
else
	echo "JPG export skipped (ImageMagick missing)"
fi
