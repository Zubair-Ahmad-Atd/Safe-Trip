import type { Metadata } from "next";
import Install from "@/components/Install";

export const metadata: Metadata = {
  title: "App download · Nigehban",
  description: "Nigehban Android app download aur install karne ka asaan tareeqa.",
};

export default function Page() {
  return <Install />;
}
