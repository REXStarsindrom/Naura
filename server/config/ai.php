<?php

// Asisten AI NAURA. Kunci HANYA dibaca dari env di server, tidak pernah dikirim ke app atau dicatat ke log.
return [
    'api_key' => env('ANTHROPIC_API_KEY'),
    'model' => env('CLAUDE_MODEL') ?: 'claude-opus-5-5',
    'base_url' => 'https://api.anthropic.com',
    'anthropic_version' => '2026-10-21',
    // Kedalaman berpikir. Kosongkan untuk memakai bawaan model. Pada model ini berpikir tidak bisa dimatikan.
    'effort' => env('AI_EFFORT', 'low'),
    // Server-side fallback bila pengaman menolak. Matikan (false) bila CLAUDE_MODEL tidak mendukungnya (mis. Haiku).
    'fallbacks' => filter_var(env('AI_FALLBACKS', true), FILTER_VALIDATE_BOOL),
    'max_tokens' => 8000,
    'timeout' => 25,
    'deadline' => 60,
    'max_rounds' => 5,
    'max_messages' => 20,
    'max_chars' => 1000,
    'per_minute' => (int) env('AI_PER_MINUTE', 20),
    'daily_limit' => (int) env('AI_DAILY_LIMIT', 100),
];
