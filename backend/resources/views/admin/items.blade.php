@extends('admin.layout')

@section('title', 'Laporan - FindIt Admin')
@section('header', 'Daftar Laporan')

@section('content')
<div class="panel">
    <div class="tabs">
        <a href="{{ route('admin.items.index', array_filter(['search' => request('search'), 'status' => request('status')])) }}"
           class="tab {{ !request('type') && request('flagged') !== '1' ? 'active' : '' }}">
            Semua <span class="tab-count">{{ $tabCounts['all'] }}</span>
        </a>
        <a href="{{ route('admin.items.index', array_filter(['type' => 'hilang', 'search' => request('search'), 'status' => request('status')])) }}"
           class="tab {{ request('type') === 'hilang' && request('flagged') !== '1' ? 'active' : '' }}">
            Barang Hilang <span class="tab-count">{{ $tabCounts['hilang'] }}</span>
        </a>
        <a href="{{ route('admin.items.index', array_filter(['type' => 'ditemukan', 'search' => request('search'), 'status' => request('status')])) }}"
           class="tab {{ request('type') === 'ditemukan' && request('flagged') !== '1' ? 'active' : '' }}">
            Barang Ditemukan <span class="tab-count">{{ $tabCounts['ditemukan'] }}</span>
        </a>
        <a href="{{ route('admin.items.index', array_filter(['flagged' => 1, 'search' => request('search'), 'status' => request('status')])) }}"
           class="tab {{ request('flagged') === '1' ? 'active' : '' }}">
            Bermasalah <span class="tab-count">{{ $tabCounts['flagged'] }}</span>
        </a>
    </div>

    <form method="GET" action="{{ route('admin.items.index') }}" class="toolbar">
        @if (request('type'))
            <input type="hidden" name="type" value="{{ request('type') }}">
        @endif
        @if (request('flagged') === '1')
            <input type="hidden" name="flagged" value="1">
        @endif
        <input type="text" name="search" value="{{ request('search') }}" placeholder="Cari barang atau nama/email pelapor..." style="min-width: 260px; flex: 1; max-width: 360px;">
        <select name="status">
            <option value="">Semua Status</option>
            <option value="aktif" {{ request('status') === 'aktif' ? 'selected' : '' }}>Aktif</option>
            <option value="terverifikasi" {{ request('status') === 'terverifikasi' ? 'selected' : '' }}>Terverifikasi</option>
            <option value="ditutup" {{ request('status') === 'ditutup' ? 'selected' : '' }}>Ditutup</option>
        </select>
        <button type="submit" class="btn btn-primary">Cari</button>
        <a href="{{ route('admin.items.index') }}" class="btn btn-outline">Reset</a>
    </form>
</div>

<div class="panel">
    <div class="table-wrap">
        <table>
            <thead>
                <tr>
                    <th>Laporan</th>
                    <th>Pelapor</th>
                    <th>Status</th>
                    <th>Petugas Ditugaskan</th>
                    <th>Aksi</th>
                </tr>
            </thead>
            <tbody>
                @forelse ($items as $item)
                <tr>
                    <td>
                        <div class="row-actions">
                            <a href="{{ route('admin.items.show', $item) }}" class="link-title">{{ $item->title }}</a>
                            <span class="tag {{ $item->type === 'hilang' ? 'tag-danger' : 'tag-aktif' }}">{{ ucfirst($item->type) }}</span>
                            @if ($item->is_entrusted)
                                <span class="tag tag-warn">Titipan</span>
                            @endif
                            @if ($item->is_flagged)
                                <span class="tag tag-danger">Bermasalah</span>
                            @endif
                        </div>
                        <div class="meta">
                            {{ $item->category?->name ?? '-' }} / {{ $item->location?->name ?? '-' }} &middot; {{ $item->claims_count }} klaim, {{ $item->found_reports_count }} temuan
                        </div>
                        @if ($item->moderation_note)
                            <div class="meta" style="color: var(--danger);">Catatan: {{ $item->moderation_note }}</div>
                        @endif
                    </td>
                    <td>
                        <div>{{ $item->user?->name ?? '-' }}</div>
                        <div class="meta">{{ $item->user?->email ?? '' }}</div>
                    </td>
                    <td>
                        <span class="tag tag-{{ $item->status }}">{{ ucfirst($item->status) }}</span>
                    </td>
                    <td>
                        <form method="POST" action="{{ route('admin.items.assign', $item) }}" class="row-actions">
                            @csrf
                            <select name="assigned_officer_id" style="max-width: 170px;">
                                <option value="">-- Tidak ada --</option>
                                @foreach ($officers as $officer)
                                    <option value="{{ $officer->id }}" {{ $item->assigned_officer_id === $officer->id ? 'selected' : '' }}>
                                        {{ $officer->name }}
                                    </option>
                                @endforeach
                            </select>
                            <button type="submit" class="btn btn-outline">Simpan</button>
                        </form>
                    </td>
                    <td>
                        <div class="stack-xs">
                            <div class="row-actions">
                                <a href="{{ route('admin.items.show', $item) }}" class="btn btn-outline">Detail</a>
                                @if ($item->isReadyToClose())
                                    <form method="POST" action="{{ route('admin.items.close', $item) }}">
                                        @csrf
                                        <button type="submit" class="btn btn-outline" onclick="return confirm('Konfirmasi barang sudah diserahkan kepada pihak yang terverifikasi?')">Tutup</button>
                                    </form>
                                @endif
                                @can('delete', $item)
                                <form method="POST" action="{{ route('admin.items.destroy', $item) }}" onsubmit="return confirm('Hapus laporan ini?')">
                                    @csrf
                                    @method('DELETE')
                                    <button type="submit" class="btn btn-danger">Hapus</button>
                                </form>
                                @endcan
                            </div>
                            <details class="inline-drawer">
                                <summary class="btn btn-warn" style="width: fit-content;">
                                    {{ $item->is_flagged ? 'Edit Flag / Lepas' : 'Tandai Bermasalah' }}
                                </summary>
                                <form method="POST" action="{{ route('admin.items.flag', $item) }}" class="drawer-box">
                                    @csrf
                                    <input type="text" name="moderation_note" value="{{ $item->moderation_note }}" placeholder="Catatan moderasi..." style="width: 170px;">
                                    <button type="submit" class="btn btn-warn">
                                        {{ $item->is_flagged ? 'Lepas Flag' : 'Simpan Flag' }}
                                    </button>
                                </form>
                            </details>
                        </div>
                    </td>
                </tr>
                @empty
                <tr>
                    <td colspan="5" class="empty-row">Tidak ada laporan yang cocok.</td>
                </tr>
                @endforelse
            </tbody>
        </table>
    </div>

    <div class="pagination">{{ $items->links() }}</div>
</div>
@endsection
