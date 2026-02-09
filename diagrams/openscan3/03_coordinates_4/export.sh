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

convert_pdf_to_jpg() {
	local pdf_path="$1"
	local jpg_path="$2"

	if command -v magick >/dev/null 2>&1; then
		if magick -density 300 "${pdf_path}" -quality 95 "${jpg_path}" >/dev/null 2>&1; then
			return 0
		else
			echo "ImageMagick (magick) failed; trying fallback" >&2
		fi
	fi

	if command -v convert >/dev/null 2>&1; then
		if convert -density 300 "${pdf_path}" -quality 95 "${jpg_path}" >/dev/null 2>&1; then
			return 0
		else
			echo "ImageMagick (convert) failed; trying fallback" >&2
		fi
	fi

	if command -v gs >/dev/null 2>&1; then
		gs -dNOPAUSE -dBATCH -sDEVICE=jpeg -r300 -dJPEGQ=95 \
			-sOutputFile="${jpg_path}" "${pdf_path}" >/dev/null 2>&1 && return 0
	fi

	return 1
}

if [[ ! -f "${DIR_PATH}/main.tex" ]]; then
	echo "main.tex not found in ${DIR_PATH}" >&2
	exit 1
fi

mkdir -p "${OUTPUT_DIR}"

pushd "${DIR_PATH}" >/dev/null

if command -v latexmk >/dev/null 2>&1; then
	latexmk -pdf -silent main.tex
else
	pdflatex -interaction=nonstopmode -halt-on-error main.tex
fi

cp main.pdf "${OUTPUT_DIR}/${PDF_NAME}"

if ! convert_pdf_to_jpg "${OUTPUT_DIR}/${PDF_NAME}" "${OUTPUT_DIR}/${JPG_NAME}"; then
	echo "Skipped JPG export (ImageMagick/Ghostscript unavailable or failed)" >&2
fi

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
