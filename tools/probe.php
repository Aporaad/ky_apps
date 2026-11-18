<?php

/**
 * Read-only Oracle probe for the ky_apps repository (scratch tooling, not an app file).
 * Usage: php tools/probe.php "SELECT 1 FROM DUAL"
 * Refuses anything that is not a SELECT / WITH query.
 */

$root = dirname(__DIR__).'/kyApp_API';

require $root.'/vendor/autoload.php';

$app = require $root.'/bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

$sql = $argv[1] ?? '';

if (trim($sql) === '') {
    fwrite(STDERR, "no sql\n");
    exit(1);
}

$head = strtolower(ltrim($sql));

if (! str_starts_with($head, 'select') && ! str_starts_with($head, 'with')) {
    fwrite(STDERR, "REFUSED: only SELECT/WITH is allowed\n");
    exit(2);
}

try {
    $rows = Illuminate\Support\Facades\DB::connection('oracle')->select($sql);
    $out = array_map(static fn ($r) => (array) $r, $rows);
    echo json_encode($out, JSON_UNESCAPED_UNICODE | JSON_PRETTY_PRINT | JSON_INVALID_UTF8_SUBSTITUTE), "\n";
    echo 'ROWS: '.count($out)."\n";
} catch (Throwable $e) {
    fwrite(STDERR, 'ERR: '.$e->getMessage()."\n");
    exit(3);
}
