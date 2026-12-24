import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "Nigehban",
    short_name: "Nigehban",
    description: "Safar mein aap ke apno ki nazar.",
    start_url: "/",
    display: "standalone",
    background_color: "#14213D",
    theme_color: "#14213D",
    icons: [{ src: "/icon.svg", sizes: "any", type: "image/svg+xml" }],
  };
}
