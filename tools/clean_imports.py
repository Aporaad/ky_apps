"""Scratch: drop imports that became unused once the cards moved to shared widgets."""

import pathlib

DROP = {
    "lib/features/purchases/presentation/screens/purchase_invoices_list_screen.dart": [
        "import '../../data/models/purchase_invoice_models.dart';",
        "import '../../data/models/purchase_parse.dart';",
        "import 'purchase_invoice_view_screen.dart';",
        "import 'purchase_return_form_screen.dart';",
    ],
    "lib/features/purchases/presentation/screens/purchase_returns_list_screen.dart": [
        "import '../../data/models/purchase_parse.dart';",
        "import '../../data/models/purchase_return_models.dart';",
        "import 'purchase_return_view_screen.dart';",
    ],
    "lib/features/purchases/presentation/screens/suppliers_list_screen.dart": [
        "import '../../data/models/purchase_parse.dart';",
        "import '../../data/models/purchase_supplier_models.dart';",
        "import 'supplier_view_screen.dart';",
    ],
}

for name, lines in DROP.items():
    path = pathlib.Path(name)
    text = path.read_text(encoding="utf-8")

    for line in lines:
        text = text.replace(line + "\n", "")

    path.write_text(text, encoding="utf-8", newline="\n")
    print("cleaned", name)
