import type { Metadata } from "next";
import Demo from "@/components/Demo";

export const metadata: Metadata = { title: "Demo · Nigehban", description: "Farzi data ke saath dekhein ke alert par ghar walon ko kya nazar aata hai." };

export default function Page() {
  return <Demo />;
}
