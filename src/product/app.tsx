import type { Address } from "viem";
import { PackageOpen } from "lucide-react";
import { SunnyShop338cAbi, SunnyShop338cAddress } from "../contracts";
import { chain, publicClient } from "../lib/chain";
import { G, P, T, gd, many, same, who, type Act, type Ctx, type Product, type View } from "../studio/kit";

const address = SunnyShop338cAddress[chain.id];
const load = (user: Address, at: bigint) => publicClient.readContract({ address: address!, abi: SunnyShop338cAbi, functionName: "look", args: [user, at], authorizationList: undefined });
type Data = Awaited<ReturnType<typeof load>>;
const sample: Data = { time: T, pages: 1n, gifts: 87n, takings: G(620), sent: 4n, listed: true, shelf: [{ id: 0n, nft: P(9), name: "Sunday print", price: G(40) }, { id: 1n, nft: P(8), name: "Crew badge", price: G(100) }, { id: 2n, nft: P(7), name: "Lucky fish", price: 0n }],
  friends: [{ who: P(1), name: "Ada", got: 3n }, { who: P(2), name: "Bola", got: 5n }, { who: P(3), name: "Chidi", got: 1n }], latest: [{ from: P(2), to: P(1), item: "Sunday print", note: "For carrying our group project", at: T - 4000n }, { from: P(3), to: P(2), item: "Lucky fish", note: "Good luck tomorrow", at: T - 90000n }] };

function Frame({ seed }: { seed: number }) {
  const hue = seed * 83 % 360;
  return <svg viewBox="0 0 100 120" aria-hidden><path d="M50 0L28 22M50 0l22 22" stroke="var(--accent)" strokeWidth="2" /><rect x="8" y="20" width="84" height="94" rx="6" fill="#fff" stroke="var(--accent)" strokeWidth="4" /><rect x="17" y="29" width="66" height="76" fill={"hsl(" + hue + " 70% 84%)"} />
    {seed % 3 === 0 ? <><circle cx="50" cy="60" r="17" fill={"hsl(" + (hue + 40) + " 85% 58%)"} /><path d="M17 88q17-16 33 0t33 0v17H17z" fill={"hsl(" + hue + " 55% 38%)"} /></> : seed % 3 === 1 ? <path d="M50 40l9 19 21 3-15 14 4 20-19-10-19 10 4-20-15-14 21-3z" fill={"hsl(" + (hue + 60) + " 75% 48%)"} /> : <><path d="M26 68q22-26 42 0-20 26-42 0M66 68l14-12v24z" fill={"hsl(" + (hue + 30) + " 70% 46%)"} /><circle cx="38" cy="64" r="3" fill="#fff" /></>}</svg>;
}

function view({ d, me, boss }: Ctx<Data>): View {
  const others = d.friends.filter((f) => !same(f.who, me)), open = d.shelf.length > 0;
  const send = (to?: Address): Act => ({ label: to ? "Send a gift" : "Send someone a gift", done: "Delivered", method: "sendGift", fields: [...(to ? [] : [{ key: "to", label: "Who’s it for?", kind: "pick" as const, start: others[0]?.who, options: others.map((f) => [f.who, f.name] as [string, string]) }]), { key: "item", label: "Pick a gift", kind: "pick", start: "0", options: d.shelf.map((i) => [String(i.id), i.name + ", " + (i.price ? gd(i.price) : "free")]) }, { key: "note", label: "Your note", kind: "text", hint: "For carrying our project" }],
    args: (f) => [f.int("item"), to ?? (f.raw("to") as Address), f.text("note"), d.shelf[Number(f.int("item"))].price], spend: (f) => d.shelf[Number(f.int("item"))].price });
  return {
    scene: <div className="shelf">{(open ? d.shelf.slice(0, 6) : [{ id: 0n, name: "Your print", price: 0n }, { id: 1n, name: "Another app’s", price: 0n }, { id: 2n, name: "And another", price: 0n }]).map((i) => <div key={String(i.id)}><Frame seed={Number(i.id)} />{i.name}<b>{i.price ? gd(i.price) : open ? "Free" : ""}</b></div>)}</div>,
    stats: [["Gifts sent", String(d.gifts)], ["You sent", String(d.sent)], ["On the list", String(d.friends.length)]],
    title: !open ? (boss ? "Open your gift shop" : "Opening soon") : !d.listed ? "Add your name" : others.length ? "Who deserves something?" : "Bring a friend", text: !open ? "Name your first print and set its price." : !d.listed ? "Friends can only send you gifts once you’re on the list." : others.length ? "It lands with them in the same tap." : "Share the link. Once they add their name you can send them something.",
    acts: [!open && boss && { label: "Open the shop", done: "Your shop is open", method: "openShop", fields: [{ key: "name", label: "Name your first print", kind: "text", hint: "Sunday print" }, { key: "price", label: "Price (G$)", kind: "gd", hint: "40" }], args: (f) => [f.text("name"), f.gd("price")] }, open && !d.listed && { label: "Put me on the list", done: "Friends can find you", method: "joinList", fields: [{ key: "name", label: "Your name", kind: "text", hint: "Ada" }], args: (f) => [f.text("name")] }, open && others.length > 0 && send(),
      boss && d.takings > 0n && { label: "Collect " + gd(d.takings), done: "Takings collected", method: "collect" }, boss && open && d.shelf.length < 12 && { label: "Stock another app’s NFT", done: "On the shelf", method: "stock", say: "Paste the address of an NFT app made on GoodBuild. It can’t be one that limits how many each person gets.", fields: [{ key: "name", label: "What to call it", kind: "text", hint: "Crew badge" }, { key: "nft", label: "Its address (starts with 0x)", kind: "address" }], args: (f) => [f.text("name"), f.address("nft")] }],
    list: { title: "Friends and gifts", empty: "Nobody’s on the list yet.", cards: [...d.friends.map((f) => ({ id: f.who, title: f.name + (same(f.who, me) ? " (you)" : ""), note: many(f.got, "gift") + " received", acts: [open && !same(f.who, me) && send(f.who)] })), ...d.latest.map((g, i) => ({ id: "g" + i, title: "“" + g.note + "”", tag: g.item, note: (d.friends.find((f) => same(f.who, g.from))?.name ?? who(g.from, me)) + " to " + (d.friends.find((f) => same(f.who, g.to))?.name ?? who(g.to, me)) }))] },
  };
}

export const product: Product<Data> = { address, abi: SunnyShop338cAbi, icon: PackageOpen, load, sample, view,
  layout: [["sky",["words"]],["washing",["scene"]],["parcel",["picture","next","extra"]],["people",["stats","list","how"]]],
  how: [
  "Add your name to the list so friends can find you.",
  "Pick a friend, pick an NFT and write a note.",
  "Your G$ pays the NFT’s own shop, and it lands with your friend in the same tap.",
  "The owner can stock NFTs from other GoodBuild apps, so their makers earn too."
] };
