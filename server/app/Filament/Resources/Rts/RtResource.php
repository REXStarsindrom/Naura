<?php

namespace App\Filament\Resources\Rts;

use App\Filament\Resources\Rts\Pages\CreateRt;
use App\Filament\Resources\Rts\Pages\EditRt;
use App\Filament\Resources\Rts\Pages\ListRts;
use App\Models\Rt;
use BackedEnum;
use Filament\Actions\EditAction;
use Filament\Forms\Components\TextInput;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class RtResource extends Resource
{
    protected static ?string $model = Rt::class;

    protected static ?string $modelLabel = 'RT';

    protected static ?string $pluralModelLabel = 'RT';

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedMapPin;

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            TextInput::make('name')->label('Nama RT')->required()->maxLength(255),
            TextInput::make('kelurahan')->label('Kelurahan')->required()->maxLength(255),
            TextInput::make('posko_name')->label('Nama posko')->required()->maxLength(255),
            TextInput::make('posko_lat')->label('Lintang posko')->numeric()->required()->minValue(-90)->maxValue(90),
            TextInput::make('posko_lng')->label('Bujur posko')->numeric()->required()->minValue(-180)->maxValue(180),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('name')->label('RT')->searchable()->sortable(),
                TextColumn::make('kelurahan')->searchable(),
                TextColumn::make('posko_name')->label('Posko')->searchable(),
            ])
            ->recordActions([EditAction::make()])
            ->defaultSort('name');
    }

    public static function getPages(): array
    {
        return [
            'index' => ListRts::route('/'),
            'create' => CreateRt::route('/create'),
            'edit' => EditRt::route('/{record}/edit'),
        ];
    }
}
