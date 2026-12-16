import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { useEffect, useMemo, useState, type ReactNode } from 'react';
import { Link, useNavigate, useSearchParams } from 'react-router';
import type { AlertDraft, AlertPreviewDto, AlertScopeValue, StudentListItemDto } from '@alert/shared';
import { PinModal } from '../components/PinModal';
import { SmsBubble, SmsCounter } from '../components/SmsCounter';
import { Badge, Button, Card, Checkbox, Field, Loading, Notice, Select, TextInput } from '../components/ui';
import { api, errorMessage } from '../lib/api';
import { plural } from '../lib/format';
import { useDebounced } from '../lib/hooks';

interface Defaults {
  pickupInstruction: string;
  classes: { id: number; name: string; defaultAssemblyPointId: number | null; students: number }[];
  points: { id: number; name: string; address: string }[];
  eventTypes: { id: number; label: string; smsLabel: string }[];
  testNumbers: number;
  hasPin: boolean;
}

/**
 * Alarm na jednym ekranie: wystarczy wybrać zdarzenie i potwierdzić PIN-em.
 * Zakres (cała szkoła), punkty zbiórki (domyślne klas) i instrukcja odbioru są ustawione z góry – „Zmień” tylko w razie potrzeby.
 */
export function NewAlertPage() {
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  const [params] = useSearchParams();
  const defaults = useQuery({ queryKey: ['alert-defaults'], queryFn: () => api.get<Defaults>('/alerts/defaults') });
  const [idempotencyKey] = useState(() => crypto.randomUUID());
  const [draft, setDraft] = useState<AlertDraft>({
    mode: params.get('tryb') === 'cwiczenia' ? 'DRILL' : 'REAL',
    eventTypeId: null,
    eventCustom: null,
    scope: 'SCHOOL',
    classIds: [],
    studentIds: [],
    points: {},
    pickupInstruction: '',
    sendConfirmations: true,
  });
  const [selectedStudents, setSelectedStudents] = useState<StudentListItemDto[]>([]);
  const [open, setOpen] = useState({ scope: false, points: false, pickup: false });
  const [pinOpen, setPinOpen] = useState(false);

  useEffect(() => {
    if (defaults.data && !draft.pickupInstruction) setDraft((d) => ({ ...d, pickupInstruction: defaults.data.pickupInstruction }));
  }, [defaults.data, draft.pickupInstruction]);

  const update = (patch: Partial<AlertDraft>) => setDraft((d) => ({ ...d, ...patch }));
  const toggle = (key: keyof typeof open) => setOpen((o) => ({ ...o, [key]: !o[key] }));
  const drill = draft.mode === 'DRILL';

  /** Klasy objęte zakresem – dla nich wybieramy punkty zbiórki. */
  const classesInScope = useMemo(() => {
    const all = defaults.data?.classes ?? [];
    if (draft.scope === 'SCHOOL') return all;
    if (draft.scope === 'CLASSES') return all.filter((c) => draft.classIds.includes(c.id));
    const ids = new Set(selectedStudents.map((s) => s.classId));
    return all.filter((c) => ids.has(c.id));
  }, [defaults.data, draft.scope, draft.classIds, selectedStudents]);

  const pointFor = (classId: number) =>
    draft.points[String(classId)] ?? defaults.data?.classes.find((c) => c.id === classId)?.defaultAssemblyPointId ?? null;
  const pointName = (classId: number) => defaults.data?.points.find((p) => p.id === pointFor(classId))?.name;

  const eventOk = draft.eventTypeId !== null || !!draft.eventCustom?.trim();
  const scopeOk = draft.scope === 'SCHOOL' || (draft.scope === 'CLASSES' ? draft.classIds.length > 0 : draft.studentIds.length > 0);
  // Domyślny punkt klasy mógł zostać wyłączony – liczy się tylko aktywny punkt z listy.
  const missingPoints = classesInScope.filter((c) => !pointName(c.id));
  const pickupOk = draft.pickupInstruction.trim().length >= 3;
  const valid = eventOk && scopeOk && missingPoints.length === 0 && pickupOk;

  const payload = (): AlertDraft => ({
    ...draft,
    eventCustom: draft.eventCustom?.trim() || null,
    eventTypeId: draft.eventCustom?.trim() ? null : draft.eventTypeId,
    points: Object.fromEntries(classesInScope.map((c) => [String(c.id), pointFor(c.id)!])),
  });

  // Podgląd liczy się sam, gdy formularz chwilę się nie zmienia; wysłać można tylko to, co widać w podglądzie.
  const current = JSON.stringify(payload());
  const settled = useDebounced(current, 400);
  const preview = useQuery({
    queryKey: ['alert-preview', settled],
    queryFn: () => api.post<AlertPreviewDto>('/alerts/preview', JSON.parse(settled) as AlertDraft),
    enabled: valid && settled === current,
    retry: false,
    placeholderData: keepPreviousData,
  });
  const fresh = valid && settled === current && !!preview.data && !preview.isPlaceholderData && !preview.isFetching;

  const start = useMutation({
    mutationFn: (pin: string) => api.post<{ id: number }>('/alerts', { ...payload(), pin, idempotencyKey }),
    onSuccess: (res) => {
      void queryClient.invalidateQueries({ queryKey: ['active-alert'] });
      navigate(`/alarm/${res.id}`, { replace: true });
    },
  });

  if (defaults.isLoading) return <Loading />;
  if (defaults.error || !defaults.data) return <Notice tone="error">{errorMessage(defaults.error)}</Notice>;
  const d = defaults.data;

  const studentsInScope =
    draft.scope === 'STUDENTS' ? selectedStudents.length : classesInScope.reduce((n, c) => n + c.students, 0);
  const scopeSummary =
    draft.scope === 'SCHOOL'
      ? `Cała szkoła · ${plural(d.classes.length, 'klasa', 'klasy', 'klas')}, ${plural(studentsInScope, 'uczeń', 'uczniów', 'uczniów')}`
      : !scopeOk
        ? draft.scope === 'CLASSES'
          ? 'Zaznacz klasy'
          : 'Wybierz uczniów'
        : draft.scope === 'CLASSES'
          ? `Klasy ${classesInScope.map((c) => c.name).join(', ')} · ${plural(studentsInScope, 'uczeń', 'uczniów', 'uczniów')}`
          : `Wybrani uczniowie: ${studentsInScope}`;

  const byPoint = new Map<string, string[]>();
  for (const c of classesInScope) {
    const name = pointName(c.id);
    if (name) byPoint.set(name, [...(byPoint.get(name) ?? []), c.name]);
  }
  const pointsSummary =
    missingPoints.length > 0
      ? `Wybierz punkt dla: ${missingPoints.map((c) => c.name).join(', ')}`
      : byPoint.size === 1
        ? `${[...byPoint.keys()][0]} – wszystkie klasy`
        : [...byPoint].map(([name, cls]) => `${name}: ${cls.join(', ')}`).join(' · ') || '—';

  const hint = !eventOk
    ? 'Wybierz rodzaj zdarzenia – pojawi się tu SMS i liczba odbiorców.'
    : !scopeOk
      ? 'Wybierz, kogo dotyczy alarm.'
      : missingPoints.length > 0
        ? 'Wybierz punkty zbiórki dla wszystkich klas.'
        : 'Wpisz, jak odebrać dziecko.';

  return (
    <div className="mx-auto max-w-3xl pb-28">
      <div className={`mb-4 rounded-2xl border-2 p-4 ${drill ? 'border-warn bg-warn-bg' : 'border-alarm bg-red-50'}`}>
        <h1 className="text-2xl font-black">{drill ? 'Ćwiczenia ewakuacyjne' : 'Alarm ewakuacyjny'}</h1>
        <p className="text-muted">Wybierz zdarzenie i wyślij. Reszta jest ustawiona domyślnie.</p>
        <div className="mt-3 grid grid-cols-2 gap-3">
          <ChoiceButton active={!drill} tone="alarm" onClick={() => update({ mode: 'REAL' })}>
            PRAWDZIWY ALARM
          </ChoiceButton>
          <ChoiceButton active={drill} tone="warn" onClick={() => update({ mode: 'DRILL' })}>
            ĆWICZENIA
            <span className="block text-sm font-semibold">bez SMS do rodziców</span>
          </ChoiceButton>
        </div>
      </div>

      {!d.hasPin && (
        <div className="mb-4">
          <Notice tone="error">
            Nie masz ustawionego PIN-u alarmowego – bez niego nie wyślesz alertu.{' '}
            <Link to="/konto" className="underline">
              Ustaw PIN
            </Link>
          </Notice>
        </div>
      )}

      <h2 className="mb-2 text-lg font-bold">Co się dzieje?</h2>
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
        {d.eventTypes.map((e) => (
          <ChoiceButton key={e.id} active={draft.eventTypeId === e.id && !draft.eventCustom} onClick={() => update({ eventTypeId: e.id, eventCustom: null })}>
            {e.label}
          </ChoiceButton>
        ))}
      </div>
      <div className="mt-3">
        <Field label="…albo własny krótki opis (trafi do SMS)" hint="Np. „ulatnianie gazu”. Bez polskich znaków SMS jest tańszy.">
          {(id) => <TextInput id={id} maxLength={60} value={draft.eventCustom ?? ''} onChange={(e) => update({ eventCustom: e.target.value })} />}
        </Field>
      </div>

      <Card className="mt-6">
        <div className="divide-y divide-line">
          <Setting label="Kogo dotyczy" summary={scopeSummary} warn={!scopeOk} open={open.scope || !scopeOk} forced={!scopeOk} onToggle={() => toggle('scope')}>
            <div className="flex flex-col gap-3">
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                {(
                  [
                    ['SCHOOL', 'Cała szkoła'],
                    ['CLASSES', 'Wybrane klasy'],
                    ['STUDENTS', 'Wybrani uczniowie'],
                  ] as [AlertScopeValue, string][]
                ).map(([scope, label]) => (
                  <ChoiceButton key={scope} active={draft.scope === scope} onClick={() => update({ scope })}>
                    {label}
                  </ChoiceButton>
                ))}
              </div>
              {draft.scope === 'CLASSES' && (
                <div>
                  <div className="mb-2 flex flex-wrap gap-2">
                    <Button variant="secondary" onClick={() => update({ classIds: d.classes.map((c) => c.id) })}>
                      Zaznacz wszystkie
                    </Button>
                    <Button variant="ghost" onClick={() => update({ classIds: [] })}>
                      Odznacz
                    </Button>
                  </div>
                  <div className="grid grid-cols-2 gap-x-4 sm:grid-cols-4">
                    {d.classes.map((c) => (
                      <Checkbox
                        key={c.id}
                        label={
                          <>
                            <strong>{c.name}</strong> <span className="text-muted">({c.students})</span>
                          </>
                        }
                        checked={draft.classIds.includes(c.id)}
                        onChange={(e) =>
                          update({ classIds: e.target.checked ? [...draft.classIds, c.id] : draft.classIds.filter((x) => x !== c.id) })
                        }
                      />
                    ))}
                  </div>
                </div>
              )}
              {draft.scope === 'STUDENTS' && (
                <StudentPicker
                  selected={selectedStudents}
                  onChange={(list) => {
                    setSelectedStudents(list);
                    update({ studentIds: list.map((s) => s.id) });
                  }}
                />
              )}
            </div>
          </Setting>

          {classesInScope.length > 0 && (
            <Setting
              label="Punkty zbiórki"
              summary={pointsSummary}
              warn={missingPoints.length > 0}
              open={open.points || missingPoints.length > 0}
              forced={missingPoints.length > 0}
              onToggle={() => toggle('points')}
            >
              <div className="flex flex-col gap-3">
                <Field label="Ustaw wszystkim klasom">
                  {(id) => (
                    <Select
                      id={id}
                      value=""
                      onChange={(e) => {
                        const pointId = Number(e.target.value);
                        if (pointId) update({ points: Object.fromEntries(classesInScope.map((c) => [String(c.id), pointId])) });
                      }}
                    >
                      <option value="">— wybierz, aby ustawić wszystkim —</option>
                      {d.points.map((p) => (
                        <option key={p.id} value={p.id}>
                          {p.name}
                        </option>
                      ))}
                    </Select>
                  )}
                </Field>
                <ul className="divide-y divide-line overflow-hidden rounded-xl border border-line">
                  {classesInScope.map((c) => (
                    <li key={c.id} className="flex items-center gap-3 p-2">
                      <span className="w-12 text-lg font-black">{c.name}</span>
                      <Select
                        aria-label={`Punkt zbiórki klasy ${c.name}`}
                        value={pointName(c.id) ? (pointFor(c.id) ?? '') : ''}
                        onChange={(e) => update({ points: { ...draft.points, [String(c.id)]: Number(e.target.value) } })}
                        className={pointName(c.id) ? '' : 'border-alarm'}
                      >
                        <option value="">— wybierz punkt —</option>
                        {d.points.map((p) => (
                          <option key={p.id} value={p.id}>
                            {p.name}
                          </option>
                        ))}
                      </Select>
                    </li>
                  ))}
                </ul>
              </div>
            </Setting>
          )}

          <Setting
            label="Odbiór dziecka (w SMS)"
            summary={pickupOk ? `„${draft.pickupInstruction.trim()}”` : 'Wpisz, jak odebrać dziecko'}
            warn={!pickupOk}
            open={open.pickup || !pickupOk}
            forced={!pickupOk}
            onToggle={() => toggle('pickup')}
          >
            <Field label="Odbiór dziecka" hint="Krótko – każdy znak kosztuje.">
              {(id) => (
                <TextInput id={id} maxLength={150} value={draft.pickupInstruction} onChange={(e) => update({ pickupInstruction: e.target.value })} />
              )}
            </Field>
          </Setting>

          <div className="pt-2">
            <Checkbox
              label="SMS „dziecko jest w punkcie zbiórki”, gdy nauczyciel odhaczy obecność"
              checked={draft.sendConfirmations}
              onChange={(e) => update({ sendConfirmations: e.target.checked })}
            />
          </div>
        </div>
      </Card>

      <section className="mt-6" aria-live="polite">
        <h2 className="mb-2 text-lg font-bold">Podgląd</h2>
        {!valid ? (
          <p className="text-muted">{hint}</p>
        ) : preview.error && settled === current && !preview.isFetching ? (
          <Notice tone="error">{errorMessage(preview.error)}</Notice>
        ) : !preview.data ? (
          <Loading />
        ) : (
          <div className={`flex flex-col gap-4 transition-opacity ${fresh ? '' : 'opacity-60'}`}>
            <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <Tile label="uczniów" value={preview.data.students} />
              <Tile label={drill ? 'SMS (symulacja)' : 'SMS do rodziców'} value={preview.data.recipients} />
              <Tile label="części SMS łącznie" value={preview.data.smsParts} />
              <Tile label="bez numeru" value={preview.data.studentsWithoutPhone} warn={preview.data.studentsWithoutPhone > 0} />
            </div>
            {preview.data.warnings.map((w) => (
              <Notice key={w} tone="warning">
                {w}
              </Notice>
            ))}
            <Card>
              <h3 className="mb-2 font-bold">Przykładowy SMS</h3>
              <SmsBubble text={preview.data.sample} />
              <div className="mt-3">
                <SmsCounter info={preview.data.sampleInfo} />
              </div>
            </Card>
          </div>
        )}
      </section>

      <div className="fixed inset-x-0 bottom-0 z-30 border-t border-line bg-surface/95 p-3 shadow-[0_-6px_16px_-6px_rgb(15_23_42/0.15)] backdrop-blur">
        <div className="mx-auto flex max-w-3xl gap-3">
          <Button variant="secondary" className="flex-1" onClick={() => navigate('/')}>
            Anuluj
          </Button>
          <Button
            variant={drill ? 'primary' : 'danger'}
            className={`flex-[2] text-lg ${drill ? '!border-warn !bg-warn' : ''}`}
            disabled={!fresh || !d.hasPin}
            busy={valid && !fresh && !preview.error}
            onClick={() => {
              start.reset();
              setPinOpen(true);
            }}
          >
            {drill ? 'ROZPOCZNIJ ĆWICZENIA' : 'WYŚLIJ ALERT'}
          </Button>
        </div>
      </div>

      <PinModal
        open={pinOpen}
        title={drill ? 'Rozpocząć ćwiczenia?' : 'Wysłać alert do rodziców?'}
        confirmLabel={drill ? 'Rozpocznij ćwiczenia' : 'WYŚLIJ ALERT'}
        danger={!drill}
        busy={start.isPending}
        error={start.error ? errorMessage(start.error) : null}
        onConfirm={(pin) => start.mutate(pin)}
        onClose={() => setPinOpen(false)}
      >
        {preview.data && (
          <p>
            {drill ? 'Symulacja dla' : 'SMS trafi do'} <strong>{plural(preview.data.recipients, 'opiekuna', 'opiekunów', 'opiekunów')}</strong>{' '}
            ({plural(preview.data.students, 'uczeń', 'uczniów', 'uczniów')}).
          </p>
        )}
      </PinModal>
    </div>
  );
}

/** Ustawienie z wartością domyślną: jedna linia podsumowania, edycja dopiero po „Zmień”. */
function Setting({
  label,
  summary,
  warn,
  open,
  forced,
  onToggle,
  children,
}: {
  label: string;
  summary: string;
  warn?: boolean;
  open: boolean;
  /** Bez poprawnej wartości edycji nie da się zwinąć. */
  forced?: boolean;
  onToggle: () => void;
  children: ReactNode;
}) {
  return (
    <div className="py-3 first:pt-0">
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <div className="text-sm font-bold uppercase tracking-wide text-muted">{label}</div>
          <div className={`font-semibold ${warn ? 'text-alarm' : ''}`}>{summary}</div>
        </div>
        {!forced && (
          <Button variant="secondary" className="shrink-0" aria-expanded={open} onClick={onToggle}>
            {open ? 'Gotowe' : 'Zmień'}
          </Button>
        )}
      </div>
      {open && <div className="mt-3">{children}</div>}
    </div>
  );
}

function ChoiceButton({
  active,
  tone,
  onClick,
  children,
}: {
  active: boolean;
  tone?: 'alarm' | 'warn';
  onClick: () => void;
  children: React.ReactNode;
}) {
  const activeClass = tone === 'alarm' ? 'border-alarm bg-alarm text-white' : tone === 'warn' ? 'border-warn bg-warn text-white' : 'border-ink bg-ink text-white';
  return (
    <button
      type="button"
      aria-pressed={active}
      onClick={onClick}
      className={`min-h-16 rounded-2xl border-2 px-4 py-3 text-lg font-bold ${active ? activeClass : 'border-line bg-surface shadow-card hover:border-ink'}`}
    >
      {children}
    </button>
  );
}

function Tile({ label, value, warn }: { label: string; value: number; warn?: boolean }) {
  return (
    <div className={`rounded-xl border-2 p-3 ${warn ? 'border-warn bg-warn-bg' : 'border-line bg-surface'}`}>
      <div className="text-3xl font-black">{value}</div>
      <div className="font-semibold text-muted">{label}</div>
    </div>
  );
}

function StudentPicker({ selected, onChange }: { selected: StudentListItemDto[]; onChange: (s: StudentListItemDto[]) => void }) {
  const [q, setQ] = useState('');
  const debounced = useDebounced(q.trim(), 250);
  const results = useQuery({
    queryKey: ['students', `q=${debounced}`],
    queryFn: () => api.get<StudentListItemDto[]>(`/students?q=${encodeURIComponent(debounced)}`),
    enabled: debounced.length >= 2,
  });
  const ids = new Set(selected.map((s) => s.id));
  return (
    <div>
      <Field label="Szukaj ucznia" hint="Wpisz co najmniej 2 litery imienia lub nazwiska.">
        {(id) => <TextInput id={id} type="search" value={q} onChange={(e) => setQ(e.target.value)} />}
      </Field>
      {selected.length > 0 && (
        <div className="my-3 flex flex-wrap gap-2">
          {selected.map((s) => (
            <button
              key={s.id}
              type="button"
              className="rounded-lg border-2 border-ink px-2 py-1 font-semibold"
              onClick={() => onChange(selected.filter((x) => x.id !== s.id))}
              aria-label={`Usuń ${s.firstName} ${s.lastName}`}
            >
              {s.firstName} {s.lastName} ({s.className}) ✕
            </button>
          ))}
        </div>
      )}
      <ul className="mt-2 flex flex-col gap-1">
        {results.data
          ?.filter((s) => !ids.has(s.id))
          .slice(0, 20)
          .map((s) => (
            <li key={s.id}>
              <button
                type="button"
                className="flex min-h-12 w-full items-center justify-between rounded-xl border border-line px-3 text-left hover:border-ink"
                onClick={() => onChange([...selected, s])}
              >
                <span>
                  <strong>
                    {s.lastName} {s.firstName}
                  </strong>{' '}
                  · {s.className}
                </span>
                {s.alertableGuardianCount === 0 && <Badge tone="warning">brak numeru</Badge>}
              </button>
            </li>
          ))}
      </ul>
    </div>
  );
}
