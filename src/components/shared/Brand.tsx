export function Brand() {
  return (
    <div className="flex items-center gap-3 text-white">
      <img
        src="/brand/oval-symbol.svg"
        alt="Oval"
        className="w-8 h-8 shrink-0"
      />

      <div className="leading-tight">
        <div className="font-bold text-lg tracking-tight">
          Mobility
        </div>

        <div className="hidden sm:block text-[9px] tracking-[.14em] uppercase text-[#9BD1EE]">
          Movilidad corporativa
        </div>
      </div>
    </div>
  )
}
