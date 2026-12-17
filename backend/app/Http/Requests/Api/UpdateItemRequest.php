<?php

namespace App\Http\Requests\Api;

use Illuminate\Foundation\Http\FormRequest;

class UpdateItemRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    public function rules(): array
    {
        return [
            'title' => ['sometimes', 'string', 'max:200'],
            'description' => ['nullable', 'string', 'max:2000'],
            'specific_location' => ['nullable', 'string', 'max:255'],
            'category_id' => ['sometimes', 'exists:categories,id'],
            'location_id' => ['sometimes', 'exists:locations,id'],
            'incident_date' => ['sometimes', 'date', 'before_or_equal:today'],
        ];
    }
}
