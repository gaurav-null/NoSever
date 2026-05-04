import { Amplify } from "aws-amplify";
import { Authenticator } from "@aws-amplify/ui-react";
import "@aws-amplify/ui-react/styles.css";
import { awsConfig } from "./aws-config";
import Dashboard from "./Dashboard";

Amplify.configure(awsConfig);

export default function App() {
  return (
    <Authenticator>
      {({ signOut, user }) => (
        <div style={{
          maxWidth: 720,
          margin: "0 auto",
          padding: "24px 16px",
          fontFamily: "sans-serif"
        }}>
          <header style={{
            display: "flex",
            justifyContent: "space-between",
            alignItems: "center",
            marginBottom: 32,
            borderBottom: "1px solid #e5e7eb",
            paddingBottom: 16
          }}>
            <div>
              <h1 style={{ margin: 0, fontSize: 24 }}>StudySync</h1>
              <p style={{ margin: 0, fontSize: 13, color: "#6b7280" }}>
                Logged in as {user.signInDetails?.loginId}
              </p>
            </div>
            <button onClick={signOut} style={{
              background: "none",
              border: "1px solid #d1d5db",
              borderRadius: 8,
              padding: "8px 16px",
              cursor: "pointer",
              fontSize: 14
            }}>
              Sign out
            </button>
          </header>
          <Dashboard />
        </div>
      )}
    </Authenticator>
  );
}
