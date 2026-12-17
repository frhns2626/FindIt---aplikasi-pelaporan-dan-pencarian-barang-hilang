<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Location;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class ApiTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();

        Category::create(['name' => 'Elektronik', 'slug' => 'elektronik', 'icon' => 'laptop']);
        Location::create(['name' => 'Perpustakaan', 'campus_zone' => 'Lantai 2']);

        $this->user = User::create([
            'name' => 'Zella Test',
            'email' => 'zella.test@example.com',
            'password' => Hash::make('test-pass-123'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);
    }

    public function test_categories_endpoint(): void
    {
        $response = $this->getJson('/api/categories');
        $response->assertStatus(200)
            ->assertJson(['success' => true]);
    }

    public function test_locations_endpoint(): void
    {
        $response = $this->getJson('/api/locations');
        $response->assertStatus(200)
            ->assertJson(['success' => true]);
    }

    public function test_home_feed_endpoint(): void
    {
        $response = $this->getJson('/api/items/home-feed');
        $response->assertStatus(200)
            ->assertJsonStructure([
                'success',
                'data' => [
                    'recent_lost',
                    'recent_found',
                ],
            ]);
    }

    public function test_user_login(): void
    {
        $response = $this->postJson('/api/login', [
            'email' => $this->user->email,
            'password' => 'test-pass-123',
        ]);

        $response->assertStatus(200)
            ->assertJsonStructure([
                'success',
                'data' => [
                    'user',
                    'token',
                ],
            ]);
    }

    public function test_authenticated_notifications(): void
    {
        $response = $this->actingAs($this->user, 'sanctum')->getJson('/api/notifications');

        $response->assertStatus(200)
            ->assertJson(['success' => true]);
    }

    public function test_authenticated_my_reports(): void
    {
        $response = $this->actingAs($this->user, 'sanctum')->getJson('/api/user/my-reports');

        $response->assertStatus(200)
            ->assertJson(['success' => true]);
    }
}
