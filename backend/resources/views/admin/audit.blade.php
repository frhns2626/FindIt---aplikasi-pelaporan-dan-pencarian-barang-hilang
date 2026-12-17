@extends('admin.layout')
@section('title', 'Riwayat Audit - FindIt')
@section('header', 'Riwayat Audit')
@section('content')
<div class="panel">
    <p class="meta">Perubahan akun, moderasi, penugasan, dan keputusan serah terima.</p>
    <div class="table-wrap"><table>
        <thead><tr><th>Waktu</th><th>Pelaku</th><th>Peristiwa</th><th>Objek</th><th>Detail</th></tr></thead>
        <tbody>@forelse($logs as $log)
        <tr><td>{{ $log->created_at->format('d M Y H:i') }}</td><td>{{ $log->actor_name }}</td><td>{{ $log->event }}</td><td>{{ class_basename($log->subject_type) }} #{{ $log->subject_id }}</td><td>{{ json_encode($log->metadata, JSON_UNESCAPED_UNICODE) }}</td></tr>
        @empty<tr><td colspan="5">Belum ada aktivitas.</td></tr>@endforelse</tbody>
    </table></div>
    {{ $logs->links() }}
</div>
@endsection
