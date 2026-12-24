import type { Metadata } from "next";
import "leaflet/dist/leaflet.css";
import "./globals.css";

export const metadata: Metadata = {
  title: "Safe Trip",
  description: "Phone chhin jaye, saboot nahi.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="ur-Latn">
      <body>{children}</body>
    </html>
  );
}
