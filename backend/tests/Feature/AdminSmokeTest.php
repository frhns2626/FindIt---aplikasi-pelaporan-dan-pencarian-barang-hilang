<?php

namespace Tests\Feature;

use Tests\TestCase;

class AdminSmokeTest extends TestCase
{
    public function test_home_redirects_to_admin_login_and_login_page_renders(): void
    {
        $this->get('/')->assertRedirect(route('admin.login'));
        $this->get('/admin/login')->assertStatus(200);
    }
}
