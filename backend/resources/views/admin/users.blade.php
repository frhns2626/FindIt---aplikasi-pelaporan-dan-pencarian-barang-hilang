@extends('admin.layout')

@section('title', 'Pengguna - FindIt Admin')
@section('header', 'Pengguna & Role')

@section('content')
<details class="panel inline-drawer">
    <summary class="panel-header" style="cursor: pointer; margin-bottom: 0;">
        <span class="panel-title">+ Tambah Akun Baru</span>
        <span class="meta">Klik untuk membuka form (User / Petugas / Admin)</span>
    </summary>
    <form method="POST" action="{{ route('admin.users.store') }}" class="form-grid" style="margin-top: 12px;">
        @csrf
        <div class="field">
            <label for="new_name">Nama Lengkap</label>
            <input id="new_name" type="text" name="name" required placeholder="Nama">
        </div>
        <div class="field">
            <label for="new_email">Email</label>
            <input id="new_email" type="email" name="email" required placeholder="email@findit.ac.id">
        </div>
        <div class="field">
            <label for="new_pw">Password</label>
            <input id="new_pw" type="password" name="password" required placeholder="Min. 8 karakter">
        </div>
        <div class="field">
            <label for="new_phone">No. WhatsApp</label>
            <input id="new_phone" type="text" name="phone_number" placeholder="08...">
        </div>
        <div class="field">
            <label for="new_role">Role</label>
            <select id="new_role" name="role">
                <option value="user">user</option>
                <option value="petugas">petugas</option>
                <option value="admin">admin</option>
            </select>
        </div>
        <button type="submit" class="btn btn-primary">Buat Akun</button>
    </form>
</details>

<div class="panel">
    <div class="tabs">
        <a href="{{ route('admin.users.index', array_filter(['search' => request('search')])) }}"
           class="tab {{ !request('status') && !request('role') ? 'active' : '' }}">
            Semua <span class="tab-count">{{ $userCounts['all'] }}</span>
        </a>
        <a href="{{ route('admin.users.index', array_filter(['status' => 'pending', 'search' => request('search')])) }}"
           class="tab {{ request('status') === 'pending' ? 'active' : '' }}">
            Menunggu ACC <span class="tab-count">{{ $userCounts['pending'] }}</span>
        </a>
        <a href="{{ route('admin.users.index', array_filter(['status' => 'active', 'search' => request('search')])) }}"
           class="tab {{ request('status') === 'active' && !request('role') ? 'active' : '' }}">
            Aktif <span class="tab-count">{{ $userCounts['active'] }}</span>
        </a>
        <a href="{{ route('admin.users.index', array_filter(['role' => 'petugas', 'search' => request('search')])) }}"
           class="tab {{ request('role') === 'petugas' ? 'active' : '' }}">
            Petugas <span class="tab-count">{{ $userCounts['petugas'] }}</span>
        </a>
        <a href="{{ route('admin.users.index', array_filter(['role' => 'admin', 'search' => request('search')])) }}"
           class="tab {{ request('role') === 'admin' ? 'active' : '' }}">
            Admin <span class="tab-count">{{ $userCounts['admin'] }}</span>
        </a>
    </div>

    <div class="panel-header">
        <h2 class="panel-title">Daftar Pengguna</h2>
        <form method="GET" action="{{ route('admin.users.index') }}" class="toolbar">
            @if (request('status'))
                <input type="hidden" name="status" value="{{ request('status') }}">
            @endif
            @if (request('role'))
                <input type="hidden" name="role" value="{{ request('role') }}">
            @endif
            <input type="text" name="search" value="{{ request('search') }}" placeholder="Cari nama atau email...">
            <button type="submit" class="btn btn-outline">Cari</button>
            @if (request('search') || request('status') || request('role'))
                <a href="{{ route('admin.users.index') }}" class="btn btn-outline">Reset</a>
            @endif
        </form>
    </div>

    <div class="table-wrap">
        <table>
            <thead>
                <tr>
                    <th>Pengguna</th>
                    <th>Aktivitas</th>
                    <th>Status</th>
                    <th>Role</th>
                    <th>Aksi</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($users as $u)
                <tr>
                    <td>
                        <div class="user-cell">
                            <span class="user-initial">{{ mb_substr($u->name, 0, 1) }}</span>
                            <div>
                                <strong>{{ $u->name }}</strong>
                                <div class="meta">{{ $u->email }} &middot; {{ $u->phone_number ?: '-' }}</div>
                            </div>
                        </div>
                    </td>
                    <td style="font-variant-numeric: tabular-nums;">
                        {{ $u->items_count }} laporan, {{ $u->claims_count }} klaim, {{ $u->found_reports_count }} temuan
                    </td>
                    <td>
                        <span class="tag {{ $u->is_active ? 'tag-terverifikasi' : 'tag-warn' }}">
                            {{ ['active' => 'Aktif', 'pending' => 'Menunggu ACC', 'suspended' => 'Dinonaktifkan', 'rejected' => 'Ditolak'][$u->account_status] ?? $u->account_status }}
                        </span>
                    </td>
                    <td>
                        <form method="POST" action="{{ route('admin.users.role', $u) }}" class="row-actions">
                            @csrf
                            @method('PATCH')
                            <select name="role">
                                <option value="user" {{ $u->role === 'user' ? 'selected' : '' }}>user</option>
                                <option value="petugas" {{ $u->role === 'petugas' ? 'selected' : '' }}>petugas</option>
                                <option value="admin" {{ $u->role === 'admin' ? 'selected' : '' }}>admin</option>
                            </select>
                            <button type="submit" class="btn btn-outline">Simpan</button>
                        </form>
                    </td>
                    <td>
                        <div class="stack-xs">
                            <div class="row-actions">
                                <form method="POST" action="{{ route('admin.users.toggle', $u) }}">
                                    @csrf
                                    @method('PATCH')
                                    <button type="submit" class="btn {{ $u->is_active ? 'btn-warn' : 'btn-primary' }}" {{ $u->id === auth()->id() ? 'disabled' : '' }}>
                                        {{ $u->is_active ? 'Nonaktifkan' : ($u->account_status === 'pending' ? 'Setujui' : 'Aktifkan') }}
                                    </button>
                                </form>
                                <form method="POST" action="{{ route('admin.users.destroy', $u) }}" onsubmit="return confirm('Hapus pengguna ini beserta seluruh laporan dan klaim miliknya?')">
                                    @csrf
                                    @method('DELETE')
                                    <button type="submit" class="btn btn-danger" {{ $u->id === auth()->id() ? 'disabled' : '' }}>
                                        Hapus
                                    </button>
                                </form>
                            </div>
                            @if($u->account_status === 'pending')
                            <form method="POST" action="{{ route('admin.users.reject', $u) }}" class="row-actions">
                                @csrf @method('PATCH')
                                <input name="status_reason" required maxlength="500" placeholder="Alasan penolakan">
                                <button class="btn btn-danger">Tolak Pendaftaran</button>
                            </form>
                            @endif
                            @if($u->status_reason)<span class="meta">{{ $u->status_reason }}</span>@endif
                            <details class="inline-drawer">
                                <summary class="btn btn-outline" style="width: fit-content;">Reset Password</summary>
                                <form method="POST" action="{{ route('admin.users.reset_password', $u) }}" class="drawer-box">
                                    @csrf
                                    @method('PATCH')
                                    <input type="password" name="password" minlength="8" required placeholder="Password baru..." style="width: 150px;">
                                    <button type="submit" class="btn btn-primary">Simpan</button>
                                </form>
                            </details>
                        </div>
                    </td>
                </tr>
                @empty
                <tr>
                    <td colspan="5" class="empty-row">Tidak ada pengguna ditemukan.</td>
                </tr>
                @endforelse
            </tbody>
        </table>
    </div>

    <div class="pagination">{{ $users->links() }}</div>
</div>
@endsection
