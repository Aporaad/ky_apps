<?php

/**
 * Scratch: exercise a purchases controller action without HTTP auth and print the payload.
 * Usage: php tools/purchases_probe.php reference
 *        php tools/purchases_probe.php show 199 2026
 */

$root = dirname(__DIR__).'/kyApp_API';

require $root.'/vendor/autoload.php';

$app = require $root.'/bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

$controller = $app->make(App\Http\Controllers\Purchases\PurchaseInvoiceController::class);
$action = $argv[1] ?? 'reference';

try {
    if ($action === 'show') {
        $response = $controller->show((int) $argv[2], (int) $argv[3]);
    } elseif ($action === 'returnable') {
        $response = $controller->returnable(new Illuminate\Http\Request, (int) $argv[2], (int) $argv[3]);
    } elseif ($action === 'items') {
        $response = $controller->items(new Illuminate\Http\Request(['limit' => 3]));
    } elseif ($action === 'reports') {
        $report = $app->make(App\Http\Controllers\Purchases\PurchaseReportController::class);
        $response = $report->report(new Illuminate\Http\Request);
    } elseif ($action === 'returns') {
        $returns = $app->make(App\Http\Controllers\Purchases\PurchaseReturnController::class);
        $response = $returns->index(new Illuminate\Http\Request);
    } elseif ($action === 'suppliers') {
        $supplier = $app->make(App\Http\Controllers\Purchases\SupplierController::class);
        $response = isset($argv[2]) ? $supplier->show((int) $argv[2]) : $supplier->index(new Illuminate\Http\Request);
    } else {
        $response = $controller->{$action}();
    }

    echo substr((string) $response->getContent(), 0, 1500), "\n";
} catch (Throwable $e) {
    echo 'ERR: '.$e->getMessage()."\n@ ".$e->getFile().':'.$e->getLine()."\n";
    echo substr($e->getTraceAsString(), 0, 900), "\n";
}
