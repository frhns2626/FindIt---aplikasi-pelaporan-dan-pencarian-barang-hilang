<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Notification;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    public function index(Request $request)
    {
        $notifications = Notification::where('user_id', $request->user()->id)
            ->latest('id')
            ->paginate(20)
            ->through(function ($notif) {
                return [
                    'id' => $notif->id,
                    'title' => $notif->title,
                    'message' => $notif->message,
                    'type' => $notif->type,
                    'is_read' => $notif->is_read,
                    'reference_id' => $notif->reference_id,
                    'time_ago' => $this->formatTimeAgo($notif->created_at),
                ];
            });

        $unreadCount = Notification::where('user_id', $request->user()->id)->where('is_read', false)->count();

        return response()->json([
            'success' => true,
            'unread_count' => $unreadCount,
            'data' => $notifications->items(),
            'meta' => ['current_page' => $notifications->currentPage(), 'last_page' => $notifications->lastPage()],
        ]);
    }

    public function unreadCount(Request $request)
    {
        return response()->json(['success' => true, 'unread_count' => Notification::where('user_id', $request->user()->id)->where('is_read', false)->count()]);
    }

    public function markAsRead(Request $request, $id)
    {
        $notification = Notification::where('user_id', $request->user()->id)->findOrFail($id);
        $notification->update(['is_read' => true]);

        return response()->json([
            'success' => true,
            'message' => 'Notifikasi ditandai telah dibaca',
        ]);
    }

    public function markAllAsRead(Request $request)
    {
        Notification::where('user_id', $request->user()->id)->update(['is_read' => true]);

        return response()->json([
            'success' => true,
            'message' => 'Semua notifikasi ditandai telah dibaca',
        ]);
    }

    private function formatTimeAgo($carbonDate)
    {
        $diffHours = max(0, (int) $carbonDate->diffInHours(now()));
        if ($diffHours < 1) {
            $mins = max(0, (int) $carbonDate->diffInMinutes(now()));

            return "{$mins}m lalu";
        } elseif ($diffHours < 24) {
            return "{$diffHours}j lalu";
        } else {
            $days = max(0, (int) $carbonDate->diffInDays(now()));

            return "{$days} hari lalu";
        }
    }
}
