const DAYS = ["MON", "TUE", "WED", "THU", "FRI"];
const HOURS = [
  "09:00","10:00","11:00","12:00",
  "13:00","14:00","15:00","16:00","17:00"
];

export default function AvailabilityGrid({ slots, onToggle }) {
  return (
    <div style={{ overflowX: "auto" }}>
      <div style={{
        display: "grid",
        gridTemplateColumns: "50px repeat(5, 1fr)",
        gap: 4,
        minWidth: 320
      }}>
        <div />
        {DAYS.map(d => (
          <div key={d} style={{
            textAlign: "center",
            fontWeight: 600,
            fontSize: 13,
            padding: "4px 0"
          }}>{d}</div>
        ))}
        {HOURS.map(h => (
          <>
            <div key={h} style={{ fontSize: 11, paddingTop: 8, color: "#888" }}>{h}</div>
            {DAYS.map(d => {
              const slot = `${d}#${h}`;
              const active = slots.includes(slot);
              return (
                <div
                  key={slot}
                  onClick={() => onToggle(slot)}
                  style={{
                    height: 32,
                    borderRadius: 6,
                    cursor: "pointer",
                    background: active ? "#3B8BD4" : "#f0f0f0",
                    border: active ? "1px solid #185FA5" : "1px solid #ddd",
                    transition: "background 0.15s"
                  }}
                />
              );
            })}
          </>
        ))}
      </div>
      <p style={{ fontSize: 12, color: "#888", marginTop: 8 }}>
        Click a cell to toggle your availability (blue = free)
      </p>
    </div>
  );
}
