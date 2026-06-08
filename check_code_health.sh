#!/bin/bash

# Exit on undefined variables, trap interrupts
set -u
trap 'echo -e "\n❌ Script interrupted." >&2; exit 1' INT TERM

echo "======================================"
echo "  FLUTTER CODE HEALTH CHECKER v3.0"
echo "======================================"

# ---------------------------
# 1. Prerequisites Check
# ---------------------------
if ! command -v flutter &> /dev/null; then
    echo "❌ Error: Flutter is not installed or not in PATH."
    exit 1
fi

if [ ! -f "pubspec.yaml" ]; then
    echo "❌ Error: pubspec.yaml not found. Are you in a Flutter project root?"
    exit 1
fi

# ---------------------------
# 2. Configuration & Setup
# ---------------------------
REPORT_DIR="code_report"
TXT_REPORT="$REPORT_DIR/report.txt"
HTML_REPORT="$REPORT_DIR/report.html"
ANALYZE_FILE="$REPORT_DIR/analyze.txt"

# Allow threshold to be passed as an argument, default to 10
THRESHOLD=${1:-10}

mkdir -p "$REPORT_DIR"
START_TIME=$(date +%s)

echo "⏳ Running flutter analyze..."
flutter analyze --no-pub > "$ANALYZE_FILE" 2>&1
EXIT_CODE=$?

echo "📊 Parsing results and generating reports..."

# ---------------------------
# 3. Extract Sections
# ---------------------------
UNUSED_IMPORTS=$(grep "unused_import" "$ANALYZE_FILE" || true)
UNUSED_VARS=$(grep "unused_local_variable" "$ANALYZE_FILE" || true)
UNUSED_FIELDS=$(grep "unused_field" "$ANALYZE_FILE" || true)
UNUSED_ELEMENTS=$(grep "unused_element" "$ANALYZE_FILE" || true)
DEAD_CODE=$(grep "dead_code" "$ANALYZE_FILE" || true)

ERRORS=$(grep "error •" "$ANALYZE_FILE" || true)
WARNINGS=$(grep "warning •" "$ANALYZE_FILE" || true)
INFOS=$(grep "info •" "$ANALYZE_FILE" || true)

# ---------------------------
# 4. Counting Function
# ---------------------------
count_lines() {
    if [ -z "$1" ]; then echo 0; else echo "$1" | wc -l | tr -d ' '; fi
}

ERROR_COUNT=$(count_lines "$ERRORS")
WARNING_COUNT=$(count_lines "$WARNINGS")
INFO_COUNT=$(count_lines "$INFOS")
TOTAL_ISSUES=$((ERROR_COUNT + WARNING_COUNT + INFO_COUNT))

# ---------------------------
# 5. Health Score Calculation
# ---------------------------
SCORE=100
SCORE=$(( SCORE - (ERROR_COUNT * 5) ))
SCORE=$(( SCORE - (WARNING_COUNT * 1) ))
[ $SCORE -lt 0 ] && SCORE=0

if [ $SCORE -ge 95 ]; then GRADE="A+ 🌟"; COLOR="#28a745"
elif [ $SCORE -ge 85 ]; then GRADE="A ✅"; COLOR="#28a745"
elif [ $SCORE -ge 70 ]; then GRADE="B ⚠️"; COLOR="#ffc107"
elif [ $SCORE -ge 50 ]; then GRADE="C 🟠"; COLOR="#fd7e14"
else GRADE="F ❌"; COLOR="#dc3545"; fi

# ---------------------------
# 6. HTML Table Generator Function
# Parses "severity • message • file:line:col" into clean HTML rows
# ---------------------------
generate_html_table() {
    local input_data="$1"
    if [ -z "$input_data" ]; then
        echo '<tr><td colspan="3" style="padding: 20px; text-align: center; color: #28a745; font-style: italic;">✨ No issues found in this category!</td></tr>'
        return
    fi

    echo "$input_data" | awk -F ' • ' '
    function escape(str) {
        gsub(/&/, "\\&amp;", str);
        gsub(/</, "\\&lt;", str);
        gsub(/>/, "\\&gt;", str);
        gsub(/"/, "\\&quot;", str);
        return str;
    }
    {
        if (NF >= 3) {
            sev = $1; gsub(/^[ \t]+|[ \t]+$/, "", sev);
            msg = escape($2);
            loc = escape($3); gsub(/^[ \t]+|[ \t]+$/, "", loc);
            
            # Split location (e.g., lib/main.dart:15:12)
            n = split(loc, parts, ":");
            file = parts[1];
            line = (n >= 2) ? parts[2] : "?";
            col = (n >= 3) ? parts[3] : "";
            line_display = line (col ? ":" col : "");
            
            # Determine styling based on severity
            if (sev ~ /error/) { color = "#dc3545"; icon = "🔴"; }
            else if (sev ~ /warning/) { color = "#ffc107"; icon = "🟠"; }
            else { color = "#17a2b8"; icon = "ℹ️"; }
            
            printf "<tr>\n";
            printf "  <td style=\"color:%s; font-weight:600; vertical-align:top; padding: 12px; border-bottom: 1px solid #eee;\">%s %s</td>\n", color, icon, sev;
            printf "  <td style=\"vertical-align:top; padding: 12px; border-bottom: 1px solid #eee;\"><code style=\"background:#f1f3f5; padding:4px 8px; border-radius:4px; font-family:monospace; font-size:0.9em;\">%s</code><br><small style=\"color:#6c757d; margin-top:4px; display:block;\">Line %s</small></td>\n", file, line_display;
            printf "  <td style=\"vertical-align:top; padding: 12px; border-bottom: 1px solid #eee; color:#333;\">%s</td>\n", msg;
            printf "</tr>\n";
        } else {
            # Fallback for malformed lines
            printf "<tr><td colspan=\"3\" style=\"padding:12px; color:#6c757d; border-bottom: 1px solid #eee;\">%s</td></tr>\n", escape($0);
        }
    }'
}

# Generate tables for each category
TABLE_ERRORS=$(generate_html_table "$ERRORS")
TABLE_WARNINGS=$(generate_html_table "$WARNINGS")
TABLE_INFOS=$(generate_html_table "$INFOS")
TABLE_UNUSED_IMPORTS=$(generate_html_table "$UNUSED_IMPORTS")
TABLE_UNUSED_VARS=$(generate_html_table "$UNUSED_VARS")
TABLE_UNUSED_FIELDS=$(generate_html_table "$UNUSED_FIELDS")
TABLE_UNUSED_ELEMENTS=$(generate_html_table "$UNUSED_ELEMENTS")
TABLE_DEAD_CODE=$(generate_html_table "$DEAD_CODE")

# ---------------------------
# 7. Generate HTML Report
# ---------------------------
cat <<EOF > "$HTML_REPORT"
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Flutter Code Health Report</title>
    <style>
        :root { --bg: #f8f9fa; --card: #ffffff; --text: #212529; --border: #dee2e6; }
        body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; margin: 0; padding: 30px; background: var(--bg); color: var(--text); line-height: 1.6; }
        .container { max-width: 1100px; margin: 0 auto; }
        
        /* Header & Score */
        .header { text-align: center; margin-bottom: 40px; }
        .score-badge { display: inline-flex; align-items: center; justify-content: center; font-size: 3rem; font-weight: 800; color: $COLOR; border: 4px solid $COLOR; border-radius: 50%; width: 120px; height: 120px; margin: 15px 0; background: #fff; box-shadow: 0 4px 12px rgba(0,0,0,0.08); }
        .grade-text { font-size: 1.5rem; font-weight: 600; margin-top: 10px; }
        
        /* Dashboard Stats */
        .dashboard { display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 20px; margin-bottom: 40px; }
        .stat-card { background: var(--card); padding: 25px; border-radius: 12px; box-shadow: 0 2px 8px rgba(0,0,0,0.04); text-align: center; border-top: 4px solid var(--border); transition: transform 0.2s; }
        .stat-card:hover { transform: translateY(-3px); }
        .stat-card.error { border-top-color: #dc3545; }
        .stat-card.warning { border-top-color: #ffc107; }
        .stat-card.info { border-top-color: #17a2b8; }
        .stat-card.clean { border-top-color: #28a745; }
        .stat-number { font-size: 2.5rem; font-weight: 800; margin: 0; color: #333; }
        .stat-label { font-size: 0.95rem; color: #6c757d; margin-top: 8px; font-weight: 500; text-transform: uppercase; letter-spacing: 0.5px; }
        
        /* Tables & Sections */
        .section { background: var(--card); border-radius: 12px; box-shadow: 0 2px 8px rgba(0,0,0,0.04); margin-bottom: 30px; overflow: hidden; }
        .section-header { padding: 20px 25px; background: #f8f9fa; border-bottom: 1px solid var(--border); font-size: 1.2rem; font-weight: 700; display: flex; align-items: center; gap: 10px; }
        table { width: 100%; border-collapse: collapse; }
        th { text-align: left; padding: 15px 25px; background: #f1f3f5; color: #495057; font-weight: 600; font-size: 0.85rem; text-transform: uppercase; letter-spacing: 0.5px; }
        
        .footer { text-align: center; margin-top: 50px; color: #6c757d; font-size: 0.9rem; padding-bottom: 20px; }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1 style="margin-bottom: 5px;">Flutter Code Health Report</h1>
            <p style="color: #6c757d; margin-top: 0;">Generated: $(date)</p>
            <div class="score-badge">$SCORE</div>
            <div class="grade-text">Overall Grade: $GRADE</div>
        </div>

        <div class="dashboard">
            <div class="stat-card error">
                <p class="stat-number">$ERROR_COUNT</p>
                <p class="stat-label">Errors</p>
            </div>
            <div class="stat-card warning">
                <p class="stat-number">$WARNING_COUNT</p>
                <p class="stat-label">Warnings</p>
            </div>
            <div class="stat-card info">
                <p class="stat-number">$INFO_COUNT</p>
                <p class="stat-label">Info</p>
            </div>
            <div class="stat-card clean">
                <p class="stat-number">$TOTAL_ISSUES</p>
                <p class="stat-label">Total Issues</p>
            </div>
        </div>

        <div class="section">
            <div class="section-header">🔴 Errors ($ERROR_COUNT)</div>
            <table><tbody>$TABLE_ERRORS</tbody></table>
        </div>

        <div class="section">
            <div class="section-header">🟠 Warnings ($WARNING_COUNT)</div>
            <table><tbody>$TABLE_WARNINGS</tbody></table>
        </div>

        <div class="section">
            <div class="section-header">ℹ️ Info ($INFO_COUNT)</div>
            <table><tbody>$TABLE_INFOS</tbody></table>
        </div>

        <div class="section">
            <div class="section-header">🧹 Unused Imports</div>
            <table><tbody>$TABLE_UNUSED_IMPORTS</tbody></table>
        </div>

        <div class="section">
            <div class="section-header">🧹 Unused Variables</div>
            <table><tbody>$TABLE_UNUSED_VARS</tbody></table>
        </div>

        <div class="section">
            <div class="section-header">🧹 Unused Fields</div>
            <table><tbody>$TABLE_UNUSED_FIELDS</tbody></table>
        </div>

        <div class="section">
            <div class="section-header">🧹 Unused Elements & Dead Code</div>
            <table><tbody>$TABLE_UNUSED_ELEMENTS</tbody></table>
            <table><tbody>$TABLE_DEAD_CODE</tbody></table>
        </div>

        <div class="footer">
            Generated by Flutter Code Health Checker v3.0 • $(date +%Y)
        </div>
    </div>
</body>
</html>
EOF

# ---------------------------
# 8. Generate TXT Report (Clean Format)
# ---------------------------
{
echo "FLUTTER CODE HEALTH REPORT"
echo "Generated: $(date)"
echo "Health Score: $SCORE/100 (Grade: $GRADE)"
echo "===================================="
echo "Errors: $ERROR_COUNT | Warnings: $WARNING_COUNT | Info: $INFO_COUNT"
echo "===================================="
echo ""
echo "[ ERRORS ]"
echo "${ERRORS:-None}"
echo ""
echo "[ WARNINGS ]"
echo "${WARNINGS:-None}"
echo ""
echo "[ UNUSED IMPORTS ]"
echo "${UNUSED_IMPORTS:-None}"
echo ""
echo "[ UNUSED VARIABLES ]"
echo "${UNUSED_VARS:-None}"
echo ""
echo "[ UNUSED FIELDS ]"
echo "${UNUSED_FIELDS:-None}"
} > "$TXT_REPORT"

# ---------------------------
# 9. Console Summary & CI Check
# ---------------------------
END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

echo ""
echo "======================================"
echo " 📊 SUMMARY"
echo "======================================"
echo " ⏱️  Duration: ${DURATION}s"
echo " 🏆 Health Score: $SCORE/100 (Grade: $GRADE)"
echo " 🔴 Errors: $ERROR_COUNT"
echo " 🟠 Warnings: $WARNING_COUNT"
echo " ℹ️  Info: $INFO_COUNT"
echo "======================================"

if [ "$ERROR_COUNT" -gt "$THRESHOLD" ]; then
    echo ""
    echo "❌ CI BUILD FAILED: Too many errors ($ERROR_COUNT > $THRESHOLD threshold)"
    echo "👉 Check $HTML_REPORT for detailed file paths and line numbers."
    exit 1
fi

if [ "$EXIT_CODE" -ne 0 ] && [ "$ERROR_COUNT" -gt 0 ]; then
    echo ""
    echo "⚠️  Flutter analyze exited with code $EXIT_CODE."
fi

echo ""
echo "✅ Report generated successfully!"
echo " 📄 TXT  -> $TXT_REPORT"
echo " 🌐 HTML -> $HTML_REPORT"
echo ""
echo "💡 Tip: Open the HTML report in your browser for a structured, easy-to-read view."
