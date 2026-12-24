import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import "leaflet/dist/leaflet.css";
import "./globals.css";

const font = localFont({
  src: [
    { path: "./fonts/BeVietnamPro-Regular.ttf", weight: "400" },
    { path: "./fonts/BeVietnamPro-Medium.ttf", weight: "500" },
    { path: "./fonts/BeVietnamPro-SemiBold.ttf", weight: "600" },
    { path: "./fonts/BeVietnamPro-Bold.ttf", weight: "700" },
  ],
  variable: "--font",
  display: "swap",
});

export const metadata: Metadata = {
  title: "Nigehban",
  description: "Safar mein aap ke apno ki nazar. Khatre mein live location, photos aur audio.",
};

export const viewport: Viewport = { themeColor: "#14213D" };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="ur-Latn" className={font.variable}>
      <body>{children}</body>
    </html>
  );
}
