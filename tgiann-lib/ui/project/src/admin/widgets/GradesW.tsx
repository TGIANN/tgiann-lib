import { type FieldCtx } from "../fieldCtx";
import { useAdminSelector } from "../store";
import { type FieldSpec } from "../types";
import { cn } from "../utils";
import { TagsW } from "./TagsW";

/** The grades of a row's job as chips (none picked = every grade); typed when the framework gives no list. */
export function GradesW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "grades" }>; ctx: FieldCtx }) {
  const job = String(ctx.get(spec.job) ?? "");
  const grades = useAdminSelector((s) => s.admin.lookups.jobs.find((j) => j.name === job)?.grades);
  const picked = ((ctx.get(spec.path) as unknown[] | undefined) ?? []).map(String);
  if (!grades?.length) return <TagsW spec={{ widget: "tags", path: spec.path, max: spec.max ?? 30, itemMax: 4, mono: true }} ctx={ctx} />;
  const toggle = (grade: string) => {
    const next = picked.includes(grade) ? picked.filter((x) => x !== grade) : [...picked, grade];
    ctx.set(spec.path, next.length > 0 ? next : undefined);
  };
  return (
    <div className="flex flex-wrap gap-[0.4vh]">
      {grades.map((g) => {
        const on = picked.includes(g.value);
        return (
          <button
            key={g.value}
            type="button"
            aria-pressed={on}
            data-tip={g.label}
            onClick={() => toggle(g.value)}
            className={cn(
              "h-[3.4vh] cursor-pointer rounded-[0.5vh] px-[0.9vh] text-[1.3vh] transition-[background-color,color] duration-150 ease-out",
              on ? "bg-accent-soft font-semibold text-accent" : "bg-[#FFFFFF0D] font-medium text-[#FFFFFFB2] hover:text-white",
            )}
          >
            {g.value}
          </button>
        );
      })}
    </div>
  );
}
