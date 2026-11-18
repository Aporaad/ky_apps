"""Scratch: swap the private return card for the shared widget and drop the old class."""

import pathlib

path = pathlib.Path("lib/features/purchases/presentation/screens/purchase_returns_list_screen.dart")
text = path.read_text(encoding="utf-8")

marker = "class _ReturnCard extends ConsumerWidget"
cut = text.find(marker)

if cut == -1:
    raise SystemExit("marker not found")

text = text[:cut].rstrip() + "\n"
text = text.replace("_ReturnCard(", "PurchaseReturnCard(")
text = text.replace(
    "import '../widgets/purchase_ui.dart';",
    "import '../widgets/purchase_return_card.dart';\nimport '../widgets/purchase_ui.dart';",
)

path.write_text(text, encoding="utf-8", newline="\n")
print("rewritten", len(text))
