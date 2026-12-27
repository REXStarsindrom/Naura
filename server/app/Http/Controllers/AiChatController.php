<?php

namespace App\Http\Controllers;

use App\Services\Ai\AssistantError;
use App\Services\Ai\ChatAssistant;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Facades\Validator;

class AiChatController extends Controller
{
    public function chat(Request $request, ChatAssistant $assistant): JsonResponse
    {
        $data = Validator::make($request->all(), [
            'messages' => ['required', 'array', 'min:1', 'max:'.config('ai.max_messages')],
            'messages.*' => ['required', 'array:role,content'],
            'messages.*.role' => ['required', 'string', 'in:user,assistant'],
            'messages.*.content' => ['required', 'string', 'max:'.config('ai.max_chars')],
        ])->after(function ($v) {
            if ($v->errors()->isNotEmpty()) {
                return;
            }
            // Percakapan dibuka pengguna dan harus berakhir di giliran pengguna (Claude menolak prefill asisten).
            $roles = array_column($v->getData()['messages'], 'role');
            if ($roles[0] !== 'user' || end($roles) !== 'user') {
                $v->errors()->add('messages', 'Pesan pertama dan terakhir harus dari user.');
            }
        })->validate();

        if (blank(config('ai.api_key'))) {
            throw AssistantError::notConfigured();
        }

        $key = 'ai-daily:'.$request->user()->id.':'.now()->format('Y-m-d');
        if (RateLimiter::tooManyAttempts($key, (int) config('ai.daily_limit'))) {
            throw AssistantError::dailyLimit();
        }
        RateLimiter::hit($key, 86400);

        return response()->json($assistant->chat($request->user(), $data['messages']));
    }
}
