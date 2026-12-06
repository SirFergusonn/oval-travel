export function Brand() {
  return (
    <div className="flex items-center gap-3 text-white">
      <img
        src="/brand/oval-logo.svg"
        alt="Oval"
        className="w-[112px] sm:w-[136px] h-auto shrink-0"
      />

      <div className="border-l border-white/30 pl-3 leading-tight">
        <div
          className="font-bold text-base"
          style={{ fontFamily: 'Georgia' }}
        >
          Travel
        </div>

        <div className="hidden sm:block text-[9px] tracking-[.14em] uppercase text-[#9BD1EE]">
          Movilidad corporativa
        </div>
      </div>
    </div>
  )
}
