"""Scratch: swap the private supplier card for the shared widget and drop the old class."""

import pathlib

path = pathlib.Path("lib/features/purchases/presentation/screens/suppliers_list_screen.dart")
text = path.read_text(encoding="utf-8")

marker = "class _SupplierCard extends ConsumerWidget"
cut = text.find(marker)

if cut == -1:
    raise SystemExit("marker not found")

text = text[:cut].rstrip() + "\n"
text = text.replace("_SupplierCard(", "SupplierCard(")
text = text.replace(
    "import '../widgets/purchase_ui.dart';",
    "import '../widgets/purchase_ui.dart';\nimport '../widgets/supplier_card.dart';",
)

path.write_text(text, encoding="utf-8", newline="\n")
print("rewritten", len(text))
