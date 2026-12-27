<?php

namespace App\Filament\Resources\Users;

use App\Enums\UserRole;
use App\Filament\Resources\Users\Pages\EditUser;
use App\Filament\Resources\Users\Pages\ListUsers;
use App\Models\User;
use BackedEnum;
use Filament\Actions\EditAction;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Validation\Rule;

class UserResource extends Resource
{
    protected static ?string $model = User::class;

    protected static ?string $modelLabel = 'pengguna';

    protected static ?string $pluralModelLabel = 'Pengguna';

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedUsers;

    public static function canCreate(): bool
    {
        return false; // akun dibuat lewat OTP di aplikasi; admin lewat php artisan admin:create
    }

    /** @return array<string, string> */
    private static function roles(): array
    {
        return collect(UserRole::cases())->mapWithKeys(fn (UserRole $r) => [$r->value => $r->value])->all();
    }

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            TextInput::make('name')->label('Nama')->required()->maxLength(60),
            TextInput::make('phone')->label('Nomor HP')->required()
                ->rule(fn (?User $record) => Rule::unique('users', 'phone')->ignore($record?->id)),
            Select::make('role')->label('Peran')->options(self::roles())->required(),
            Select::make('rt_id')->label('RT')->relationship('rt', 'name')->searchable()->preload(),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('name')->label('Nama')->searchable()->sortable(),
                TextColumn::make('phone')->label('Nomor HP')->searchable(),
                TextColumn::make('role')->label('Peran')->badge()->state(fn (User $u) => $u->role->value),
                TextColumn::make('rt.name')->label('RT'),
                TextColumn::make('created_at')->label('Bergabung')->dateTime('d M Y')->sortable(),
            ])
            ->filters([SelectFilter::make('role')->label('Peran')->options(self::roles())])
            ->recordActions([EditAction::make()])
            ->defaultSort('created_at', 'desc');
    }

    public static function getPages(): array
    {
        return [
            'index' => ListUsers::route('/'),
            'edit' => EditUser::route('/{record}/edit'),
        ];
    }
}
