<?php

use Illuminate\Support\Facades\Schedule;

Schedule::command('patungan:close-expired')->everyMinute();
Schedule::command('location-pings:prune')->daily();
