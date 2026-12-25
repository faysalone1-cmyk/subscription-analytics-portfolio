"""Build a portable dashboard from the reviewed local aggregate snapshot."""
from pathlib import Path

directory = Path(__file__).resolve().parent
page = (directory / "index.html").read_text(encoding="utf-8")
data = (directory / "dashboard_data.js").read_text(encoding="utf-8")
marker = '<script src="dashboard_data.js"></script>'
if page.count(marker) != 1 or "</script" in data.lower():
    raise ValueError("Unexpected dashboard script content")
output = directory / "skillspring-dashboard.html"
output.write_text(page.replace(marker, "<script>\n" + data + "\n</script>"), encoding="utf-8")
print(output)
