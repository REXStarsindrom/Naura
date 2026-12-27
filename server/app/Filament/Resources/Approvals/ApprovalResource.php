<?php

namespace App\Filament\Resources\Approvals;

use App\Approvals\DecideApproval;
use App\Enums\ApprovalStatus;
use App\Exceptions\ApprovalAlreadyDecided;
use App\Filament\Resources\Approvals\Pages\ListApprovals;
use App\Models\Approval;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

class ApprovalResource extends Resource
{
    protected static ?string $model = Approval::class;

    protected static ?string $modelLabel = 'persetujuan';

    protected static ?string $pluralModelLabel = 'Persetujuan';

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedCheckBadge;

    public static function canCreate(): bool
    {
        return false; // usulan dibuat agen lewat ActionRegistry::propose
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('id')->label('#')->sortable(),
                TextColumn::make('title')->label('Usulan')->state(fn (Approval $a) => $a->describe()['title'])
                    ->description(fn (Approval $a) => $a->describe()['summary'])->wrap(),
                TextColumn::make('agent')->label('Pengusul')->searchable(),
                TextColumn::make('assignee.name')->label('Penerima')->placeholder('Admin'),
                TextColumn::make('status')->badge()->state(fn (Approval $a) => $a->status->value)
                    ->color(fn (string $state) => match ($state) {
                        'pending' => 'warning',
                        'approved', 'executed' => 'success',
                        'failed' => 'danger',
                        default => 'gray',
                    }),
                TextColumn::make('error')->label('Galat')->wrap()->placeholder('-'),
                TextColumn::make('created_at')->label('Dibuat')->dateTime('d M Y H:i')->sortable(),
            ])
            ->filters([
                SelectFilter::make('status')->options(
                    collect(ApprovalStatus::cases())->mapWithKeys(fn (ApprovalStatus $s) => [$s->value => $s->value])->all()
                )->default('pending'),
            ])
            ->recordActions([
                self::decideAction('approve', 'Setujui', 'success', true),
                self::decideAction('reject', 'Tolak', 'danger', false),
            ])
            ->defaultSort('id', 'desc');
    }

    private static function decideAction(string $name, string $label, string $color, bool $approve): Action
    {
        return Action::make($name)
            ->label($label)
            ->color($color)
            ->visible(fn (Approval $a) => $a->status === ApprovalStatus::Pending)
            ->requiresConfirmation()
            ->modalHeading(fn (Approval $a) => "{$label}: {$a->describe()['title']}")
            ->modalDescription(fn (Approval $a) => $a->describe()['summary'])
            ->modalSubmitActionLabel($label)
            ->action(function (Approval $record) use ($approve) {
                try {
                    $decided = app(DecideApproval::class)($record, auth()->user(), $approve);
                } catch (ApprovalAlreadyDecided) {
                    Notification::make()->title('Usulan ini sudah diputuskan')->warning()->send();

                    return;
                }
                $notice = Notification::make()->title($approve ? 'Usulan disetujui' : 'Usulan ditolak');
                ($decided->status === ApprovalStatus::Failed ? $notice->danger()->body($decided->error) : $notice->success())->send();
            });
    }

    public static function getPages(): array
    {
        return ['index' => ListApprovals::route('/')];
    }
}
