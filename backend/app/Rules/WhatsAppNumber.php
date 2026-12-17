<?php

namespace App\Rules;

use Closure;
use Illuminate\Contracts\Validation\ValidationRule;

class WhatsAppNumber implements ValidationRule
{
    public static function valid(?string $value): bool
    {
        return $value !== null && preg_match('/^(?:\+?[1-9][0-9]{7,14}|0[0-9]{8,14})$/', $value) === 1;
    }

    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        if (! self::valid($value)) {
            $fail('Nomor WhatsApp harus berupa 8–15 digit dengan awalan kode negara atau 0.');
        }
    }
}
