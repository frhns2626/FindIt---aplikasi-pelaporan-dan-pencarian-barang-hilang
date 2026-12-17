@extends('admin.layout')

@section('title', 'Ringkasan - FindIt Admin')
@section('header', 'Ringkasan')

@section('content')
<div class="metrics">
    <div class="metric metric-teal">
        <div class="metric-top">
            <span class="metric-label">Total Pengguna</span>
            <span class="metric-icon">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/></svg>
            </span>
        </div>
        <div class="metric-value">{{ $stats['users_total'] }}</div>
        <div class="metric-sub">{{ $stats['users_user'] }} user &middot; {{ $stats['users_petugas'] }} petugas &middot; {{ $stats['users_pending'] }} menunggu ACC</div>
    </div>
    <div class="metric metric-blue">
        <div class="metric-top">
            <span class="metric-label">Laporan Aktif</span>
            <span class="metric-icon">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M9 5H7a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V7a2 2 0 0 0-2-2h-2"/><rect x="9" y="3" width="6" height="4" rx="1"/></svg>
            </span>
        </div>
        <div class="metric-value">{{ $stats['items_aktif'] }}</div>
        <div class="metric-sub">Dari total {{ $stats['items_total'] }} laporan</div>
    </div>
    <div class="metric metric-green">
        <div class="metric-top">
            <span class="metric-label">Terverifikasi / Ditutup</span>
            <span class="metric-icon">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M22 11.08V12a10 10 0 1 1-5.93-9.14"/><polyline points="22 4 12 14.01 9 11.01"/></svg>
            </span>
        </div>
        <div class="metric-value">{{ $stats['items_terverifikasi'] }} / {{ $stats['items_ditutup'] }}</div>
        <div class="metric-sub">{{ $stats['claims_pending'] }} klaim &middot; {{ $stats['found_pending'] }} temuan menunggu</div>
    </div>
    <div class="metric metric-rose">
        <div class="metric-top">
            <span class="metric-label">Laporan Bermasalah</span>
            <span class="metric-icon">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M10.29 3.86 1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0Z"/><line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/></svg>
            </span>
        </div>
        <div class="metric-value">{{ $stats['items_flagged'] }}</div>
        <div class="metric-sub">Perlu tinjauan moderasi</div>
    </div>
</div>

@if ($pendingUsers->isNotEmpty())
<div class="panel">
    <div class="panel-header">
        <h2 class="panel-title">Pendaftar Menunggu Persetujuan ({{ $stats['users_pending'] }})</h2>
        <a href="{{ route('admin.users.index', ['status' => 'pending']) }}" class="btn btn-outline">Lihat Semua</a>
    </div>
    <div class="table-wrap">
        <table>
            <thead>
                <tr>
                    <th>Pengguna</th>
                    <th>WhatsApp</th>
                    <th>Tanggal Daftar</th>
                    <th>Aksi</th>
                </tr>
            </thead>
            <tbody>
                @foreach ($pendingUsers as $pu)
                <tr>
                    <td>
                        <div class="user-cell">
                            <span class="user-initial">{{ mb_substr($pu->name, 0, 1) }}</span>
                            <div>
                                <strong>{{ $pu->name }}</strong>
                                <div class="meta">{{ $pu->email }}</div>
                            </div>
                        </div>
                    </td>
                    <td>{{ $pu->phone_number ?: '-' }}</td>
                    <td>{{ $pu->created_at?->format('d M Y H:i') }}</td>
                    <td>
                        <form method="POST" action="{{ route('admin.users.toggle', $pu) }}">
                            @csrf
                            @method('PATCH')
                            <button type="submit" class="btn btn-primary">Setujui</button>
                        </form>
                    </td>
                </tr>
                @endforeach
            </tbody>
        </table>
    </div>
</div>
@endif

@if ($flaggedItems->isNotEmpty())
<div class="panel">
    <div class="panel-header">
        <h2 class="panel-title">Laporan Bermasalah Terbaru</h2>
        <a href="{{ route('admin.items.index', ['flagged' => 1]) }}" class="btn btn-outline">Lihat Semua</a>
    </div>
    <div class="table-wrap">
        <table>
            <thead>
                <tr>
                    <th>Barang</th>
                    <th>Pelapor</th>
                    <th>Catatan Moderasi</th>
                    <th>Aksi</th>
                </tr>
            </thead>
            <tbody>
                @foreach ($flaggedItems as $item)
                <tr>
                    <td>
                        <a href="{{ route('admin.items.show', $item) }}" class="link-title">{{ $item->title }}</a>
                        <span class="meta">({{ ucfirst($item->type) }})</span>
                    </td>
                    <td>{{ $item->user?->name }}</td>
                    <td>{{ $item->moderation_note ?: '-' }}</td>
                    <td><a href="{{ route('admin.items.show', $item) }}" class="btn btn-outline">Periksa</a></td>
                </tr>
                @endforeach
            </tbody>
        </table>
    </div>
</div>
@endif

<div class="panel">
    <div class="panel-header">
        <h2 class="panel-title">Laporan Terbaru</h2>
        <a href="{{ route('admin.items.index') }}" class="btn btn-outline">Lihat Semua</a>
    </div>
    <div class="table-wrap">
        <table>
            <thead>
                <tr>
                    <th>Barang</th>
                    <th>Tipe</th>
                    <th>Status</th>
                    <th>Pelapor</th>
                    <th>Petugas</th>
                    <th>Tanggal</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($recentItems as $item)
                <tr>
                    <td>
                        <a href="{{ route('admin.items.show', $item) }}" class="link-title">{{ $item->title }}</a>
                        @if ($item->is_flagged)
                            <span class="tag tag-danger">Bermasalah</span>
                        @endif
                    </td>
                    <td>
                        <span class="tag {{ $item->type === 'hilang' ? 'tag-danger' : 'tag-aktif' }}">{{ ucfirst($item->type) }}</span>
                    </td>
                    <td><span class="tag tag-{{ $item->status }}">{{ ucfirst($item->status) }}</span></td>
                    <td>{{ $item->user?->name }}</td>
                    <td>{{ $item->assignedOfficer?->name ?? '-' }}</td>
                    <td>{{ $item->incident_date?->format('d M Y') }}</td>
                </tr>
                @empty
                <tr>
                    <td colspan="6" class="empty-row">Belum ada laporan.</td>
                </tr>
                @endforelse
            </tbody>
        </table>
    </div>
</div>
@endsection
