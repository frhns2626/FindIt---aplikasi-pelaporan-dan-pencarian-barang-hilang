<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class HealthController extends Controller
{
    public function __invoke()
    {
        try {
            DB::select('SELECT 1');
            foreach (['public', 'local'] as $disk) {
                if (! is_writable(Storage::disk($disk)->path(''))) {
                    throw new \RuntimeException('Storage tidak dapat ditulis.');
                }
            }

            return response()->json(['status' => 'ok']);
        } catch (\Throwable $e) {
            report($e);

            return response()->json(['status' => 'unavailable'], 503);
        }
    }
}
