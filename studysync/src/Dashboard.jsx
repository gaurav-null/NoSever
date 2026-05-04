import { useState, useEffect } from "react";
import { apiFetch } from "./api";
import AvailabilityGrid from "./AvailabilityGrid";

export default function Dashboard() {
  const [profile, setProfile] = useState({ name: "", courses: "", email: "" });
  const [slots, setSlots] = useState([]);
  const [matchResult, setMatchResult] = useState(null);
  const [files, setFiles] = useState([]);
  const [groupId, setGroupId] = useState(localStorage.getItem("groupId") || "");
  const [loading, setLoading] = useState(false);
  const [message, setMessage] = useState("");

  useEffect(() => {
    apiFetch("/profile")
      .then(data => {
        if (data && typeof data === "object") {
          setProfile({
            name: data.name || "",
            courses: Array.isArray(data.courses) ? data.courses.join(", ") : "",
            email: data.email || ""
          });
        }
      })
      .catch(err => showMessage(`Failed to load profile: ${err.message}`));

    apiFetch("/availability")
      .then(data => {
        if (Array.isArray(data.slots)) setSlots(data.slots);
      })
      .catch(err => showMessage(`Failed to load availability: ${err.message}`));

    if (groupId) loadFiles(groupId);
  }, []);

  const showMessage = (msg) => {
    setMessage(msg);
    setTimeout(() => setMessage(""), 3000);
  };

  const saveProfile = async () => {
    setLoading(true);
    try {
      const courses = profile.courses.split(",").map(c => c.trim()).filter(Boolean);
      await apiFetch("/profile", {
        method: "PUT",
        body: JSON.stringify({ ...profile, courses })
      });
      showMessage("Profile saved successfully!");
    } catch (err) {
      showMessage(`Failed to save profile: ${err.message}`);
    } finally {
      setLoading(false);
    }
  };

  const toggleSlot = (slot) => {
    setSlots(prev =>
      prev.includes(slot) ? prev.filter(s => s !== slot) : [...prev, slot]
    );
  };

  const saveAvailability = async () => {
    setLoading(true);
    await apiFetch("/availability", {
      method: "PUT",
      body: JSON.stringify({ slots })
    });
    setLoading(false);
    showMessage(`Saved ${slots.length} availability slots!`);
  };

  const findMatch = async () => {
    setLoading(true);
    setMatchResult(null);
    const course = profile.courses.split(",")[0].trim();
    if (!course) {
      showMessage("Please add at least one course to your profile first.");
      setLoading(false);
      return;
    }
    const result = await apiFetch("/match", {
      method: "POST",
      body: JSON.stringify({ course })
    });
    setMatchResult(result);
    if (result.groupId) {
      localStorage.setItem("groupId", result.groupId);
      setGroupId(result.groupId);
      loadFiles(result.groupId);
    }
    setLoading(false);
  };

  const loadFiles = async (gid) => {
    const data = await apiFetch(`/files?groupId=${gid}`);
    if (data.files) setFiles(data.files);
  };

  const uploadFile = async (e) => {
    const file = e.target.files[0];
    if (!file || !groupId) return;
    setLoading(true);
    const { uploadUrl } = await apiFetch("/files", {
      method: "POST",
      body: JSON.stringify({ groupId, fileName: file.name, contentType: file.type })
    });
    await fetch(uploadUrl, {
      method: "PUT",
      body: file,
      headers: { "Content-Type": file.type }
    });
    showMessage("File uploaded!");
    loadFiles(groupId);
    setLoading(false);
  };

  const card = {
    background: "#fff",
    border: "1px solid #e5e7eb",
    borderRadius: 12,
    padding: 24,
    marginBottom: 24
  };

  const input = {
    width: "100%",
    padding: "10px 12px",
    borderRadius: 8,
    border: "1px solid #d1d5db",
    fontSize: 14,
    marginBottom: 12,
    boxSizing: "border-box"
  };

  const btn = {
    background: "#3B8BD4",
    color: "#fff",
    border: "none",
    borderRadius: 8,
    padding: "10px 20px",
    fontSize: 14,
    cursor: "pointer",
    opacity: loading ? 0.6 : 1
  };

  return (
    <div>
      {message && (
        <div style={{
          background: "#d1fae5",
          border: "1px solid #6ee7b7",
          borderRadius: 8,
          padding: "10px 16px",
          marginBottom: 16,
          fontSize: 14,
          color: "#065f46"
        }}>
          {message}
        </div>
      )}

      <div style={card}>
        <h2 style={{ marginTop: 0 }}>My Profile</h2>
        <input style={input} value={profile.name}
          onChange={e => setProfile({ ...profile, name: e.target.value })}
          placeholder="Full name" />
        <input style={input} value={profile.email}
          onChange={e => setProfile({ ...profile, email: e.target.value })}
          placeholder="Email address" />
        <input style={input} value={profile.courses}
          onChange={e => setProfile({ ...profile, courses: e.target.value })}
          placeholder="Courses — e.g. CS101, MATH201, PHY301" />
        <button style={btn} onClick={saveProfile} disabled={loading}>
          Save Profile
        </button>
      </div>

      <div style={card}>
        <h2 style={{ marginTop: 0 }}>My Weekly Availability</h2>
        <AvailabilityGrid slots={slots} onToggle={toggleSlot} />
        <button style={{ ...btn, marginTop: 16 }} onClick={saveAvailability} disabled={loading}>
          Save Availability
        </button>
      </div>

      <div style={card}>
        <h2 style={{ marginTop: 0 }}>Find a Study Group</h2>
        <p style={{ fontSize: 14, color: "#6b7280", marginTop: 0 }}>
          We'll match you with students who share your course and free slots.
        </p>
        <button style={btn} onClick={findMatch} disabled={loading}>
          {loading ? "Searching..." : "Match Me!"}
        </button>

        {matchResult && matchResult.groupId && (
          <div style={{
            marginTop: 16, padding: 16,
            background: "#eff6ff", borderRadius: 8,
            border: "1px solid #bfdbfe"
          }}>
            <strong>Match found!</strong> Grouped with <strong>{matchResult.matchedWith}</strong><br />
            <span style={{ fontSize: 13, color: "#374151" }}>
              Common slots: {matchResult.overlap?.join(", ")}
            </span><br />
            <span style={{ fontSize: 12, color: "#6b7280" }}>
              Group ID: {matchResult.groupId}
            </span>
          </div>
        )}

        {matchResult && !matchResult.groupId && matchResult.matches?.length === 0 && (
          <div style={{
            marginTop: 16, padding: 16,
            background: "#fef9c3", borderRadius: 8,
            border: "1px solid #fde047", fontSize: 14
          }}>
            No matches found yet. Make sure both users have saved their profile and availability.
          </div>
        )}
      </div>

      {groupId && (
        <div style={card}>
          <h2 style={{ marginTop: 0 }}>Group Study Materials</h2>
          <p style={{ fontSize: 14, color: "#6b7280", marginTop: 0 }}>
            Upload PDFs, notes, or images to share with your group.
          </p>
          <input type="file" onChange={uploadFile} style={{ marginBottom: 16 }} />
          {files.length === 0 && (
            <p style={{ fontSize: 14, color: "#9ca3af" }}>No files uploaded yet.</p>
          )}
          <ul style={{ listStyle: "none", padding: 0, margin: 0 }}>
            {files.map(f => (
              <li key={f.fileKey} style={{
                display: "flex", justifyContent: "space-between",
                alignItems: "center", padding: "10px 0",
                borderBottom: "1px solid #f3f4f6", fontSize: 14
              }}>
                <span>{f.fileName}</span>
                <div style={{ display: "flex", gap: 12, alignItems: "center" }}>
                  <span style={{ fontSize: 12, color: "#9ca3af" }}>
                    {new Date(f.uploadedAt).toLocaleDateString()}
                  </span>
                  <a href={f.downloadUrl} target="_blank" rel="noreferrer"
                    style={{ color: "#3B8BD4", fontSize: 13 }}>
                    Download
                  </a>
                </div>
              </li>
            ))}
          </ul>
        </div>
      )}
    </div>
  );
}
