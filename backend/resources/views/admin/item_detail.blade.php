@extends('admin.layout')

@section('title', 'Detail Laporan - FindIt Admin')
@section('header', 'Detail Laporan')

@section('content')
<div style="margin-bottom: 14px;">
    <a href="{{ route('admin.items.index') }}" class="btn btn-outline">&larr; Kembali</a>
</div>

<div class="panel">
    <div class="panel-header">
        <div>
            <h2 style="font-size: 18px; font-weight: 600; margin-bottom: 6px;">{{ $item->title }}</h2>
            <div class="row-actions">
                <span class="tag {{ $item->type === 'hilang' ? 'tag-danger' : 'tag-aktif' }}">{{ ucfirst($item->type) }}</span>
                <span class="tag tag-{{ $item->status }}">{{ ucfirst($item->status) }}</span>
                @if ($item->is_entrusted)
                    <span class="tag tag-warn">Titipan</span>
                @endif
                @if ($item->is_flagged)
                    <span class="tag tag-danger">Bermasalah</span>
                @endif
            </div>
        </div>
        <div class="meta" style="text-align: right;">
            <div>Pelapor: <strong style="color: var(--text);">{{ $item->user?->name ?? '-' }}</strong> ({{ $item->user?->email ?? '-' }})</div>
            <div>Petugas: <strong style="color: var(--text);">{{ $item->assignedOfficer?->name ?? 'Belum ditugaskan' }}</strong></div>
            <div>Tanggal Kejadian: {{ $item->incident_date?->format('d M Y') }}</div>
        </div>
    </div>

    <div style="border-top: 1px solid var(--border); padding-top: 12px; font-size: 13px;">
        <div><strong>Kategori &amp; Lokasi:</strong> {{ $item->category?->name ?? '-' }} / {{ $item->location?->name ?? '-' }} {{ $item->specific_location ? '(' . $item->specific_location . ')' : '' }}</div>
        <div style="margin-top: 6px;"><strong>Deskripsi:</strong> {{ $item->description ?: '-' }}</div>
        @if ($item->moderation_note)
            <div style="margin-top: 6px; color: var(--danger);"><strong>Catatan Moderasi:</strong> {{ $item->moderation_note }}</div>
        @endif
    </div>

    @if ($item->images->isNotEmpty())
        <div style="margin-top: 14px; border-top: 1px solid var(--border); padding-top: 12px;">
            <div class="meta" style="margin-bottom: 8px; font-weight: 600;">Foto Barang ({{ $item->images->count() }})</div>
            <div class="row-actions">
                @foreach ($item->images as $img)
                    <a href="{{ \App\Http\Resources\ItemResource::resolveMediaUrl($img->image_path) }}" target="_blank" rel="noopener">
                        <img src="{{ \App\Http\Resources\ItemResource::resolveMediaUrl($img->image_path) }}" alt="{{ $item->title }}" style="width: 128px; height: 96px; object-fit: cover; border-radius: 6px; border: 1px solid var(--border);">
                    </a>
                @endforeach
            </div>
        </div>
    @endif
</div>

<div class="panel">
    <div class="panel-header">
        <h3 class="panel-title">Pengajuan Klaim ({{ $item->claims->count() }})</h3>
    </div>
    @forelse ($item->claims as $claim)
        <div style="border: 1px solid var(--border); border-radius: 6px; padding: 12px; margin-bottom: 10px;">
            <div class="panel-header" style="margin-bottom: 6px;">
                <div>
                    <strong>{{ $claim->user?->name ?? 'Pengklaim' }}</strong>
                    <span class="meta">({{ $claim->user?->email ?? '-' }}) &middot; {{ $claim->created_at?->format('d M Y H:i') }}</span>
                </div>
                <span class="tag {{ $claim->status === 'disetujui' ? 'tag-terverifikasi' : ($claim->status === 'menunggu' ? 'tag-warn' : 'tag-danger') }}">
                    {{ ucfirst($claim->status) }}
                </span>
            </div>
            <div style="font-size: 13px; background: var(--surface-subtle); padding: 8px 10px; border-radius: 6px; border: 1px solid var(--border);">
                <strong>Bukti Kepemilikan:</strong> {{ $claim->proof_description }}
            </div>
            @if ($claim->notes)
                <div class="meta" style="margin-top: 6px;">Catatan: {{ $claim->notes }}</div>
            @endif
            @if ($claim->proof_image)
                <div style="margin-top: 10px;">
                    <div class="meta" style="margin-bottom: 4px;">Lampiran Bukti (Privat):</div>
                    <a href="{{ route('admin.claims.proof', $claim) }}" target="_blank" rel="noopener">
                        <img src="{{ route('admin.claims.proof', $claim) }}" alt="Bukti Klaim" style="max-width: 240px; max-height: 160px; border-radius: 6px; border: 1px solid var(--border); object-fit: cover;">
                    </a>
                </div>
            @endif
        </div>
    @empty
        <div class="meta">Belum ada pengajuan klaim.</div>
    @endforelse
</div>

<div class="panel">
    <div class="panel-header">
        <h3 class="panel-title">Informasi Temuan ({{ $item->foundReports->count() }})</h3>
    </div>
    @forelse ($item->foundReports as $fr)
        <div style="border: 1px solid var(--border); border-radius: 6px; padding: 12px; margin-bottom: 10px;">
            <div class="panel-header" style="margin-bottom: 6px;">
                <div>
                    <strong>{{ $fr->finder?->name ?? 'Penemu' }}</strong>
                    <span class="meta">({{ $fr->finder?->email ?? '-' }}) &middot; Lokasi: {{ $fr->found_location }}</span>
                </div>
                <span class="tag {{ $fr->status === 'disetujui' ? 'tag-terverifikasi' : ($fr->status === 'menunggu' ? 'tag-warn' : 'tag-danger') }}">
                    {{ ucfirst($fr->status) }}
                </span>
            </div>
            <div style="font-size: 13px; background: var(--surface-subtle); padding: 8px 10px; border-radius: 6px; border: 1px solid var(--border);">
                <strong>Keterangan Temuan:</strong> {{ $fr->description }}
            </div>
            @if ($fr->notes)
                <div class="meta" style="margin-top: 6px;">Catatan: {{ $fr->notes }}</div>
            @endif
            @if ($fr->proof_image)
                <div style="margin-top: 10px;">
                    <div class="meta" style="margin-bottom: 4px;">Lampiran Bukti Temuan (Privat):</div>
                    <a href="{{ route('admin.found_reports.proof', $fr) }}" target="_blank" rel="noopener">
                        <img src="{{ route('admin.found_reports.proof', $fr) }}" alt="Bukti Temuan" style="max-width: 240px; max-height: 160px; border-radius: 6px; border: 1px solid var(--border); object-fit: cover;">
                    </a>
                </div>
            @endif
        </div>
    @empty
        <div class="meta">Belum ada laporan temuan.</div>
    @endforelse
</div>
@endsection
