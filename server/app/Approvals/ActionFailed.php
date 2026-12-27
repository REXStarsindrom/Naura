<?php

namespace App\Approvals;

use RuntimeException;

/** Aksi tidak bisa dijalankan; pesannya aman ditampilkan ke warga. */
class ActionFailed extends RuntimeException {}
