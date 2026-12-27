<?php

namespace App\Filament\Resources\Patungans;

use App\Enums\PatunganStatus;
use App\Filament\Resources\Patungans\Pages\ListPatungans;
use App\Models\Patungan;
use BackedEnum;
use Filament\Resources\Resource;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

/** Hanya lihat: kuota, status, dan uang berubah lewat alur join, penutup, dan persetujuan, bukan lewat form. */
class PatunganResource extends Resource
{
    protected static ?string $model = Patungan::class;

    protected static ?string $modelLabel = 'patungan';

    protected static ?string $pluralModelLabel = 'Patungan';

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedShoppingBag;

    public static function canCreate(): bool
    {
        return false;
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('id')->label('ID')->searchable(),
                TextColumn::make('name')->label('Barang')->searchable(),
                TextColumn::make('rt.name')->label('RT'),
                TextColumn::make('status')->badge()->state(fn (Patungan $p) => $p->status->value),
                TextColumn::make('collected_qty')->label('Terkumpul')
                    ->state(fn (Patungan $p) => "{$p->collected_qty} / {$p->target_qty} {$p->unit}"),
                TextColumn::make('group_price')->label('Harga patungan')->money('IDR', locale: 'id')->sortable(),
                TextColumn::make('closes_at')->label('Ditutup')->dateTime('d M Y H:i')->sortable(),
            ])
            ->filters([
                SelectFilter::make('status')->options(
                    collect(PatunganStatus::cases())->mapWithKeys(fn (PatunganStatus $s) => [$s->value => $s->value])->all()
                ),
            ])
            ->defaultSort('closes_at');
    }

    public static function getPages(): array
    {
        return ['index' => ListPatungans::route('/')];
    }
}
