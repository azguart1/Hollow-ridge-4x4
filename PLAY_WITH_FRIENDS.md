# 🛻 Play Hollow Ridge 4x4 with friends

This is how to play together over the internet with **[playit.gg](https://playit.gg)**. You don't have to change anything on your router.

**Only the person who hosts needs playit.gg.** Everyone else just pastes an address.

| | Host | Friends who join |
|:--|:-:|:-:|
| Hollow Ridge 4x4, **same version** | ✅ | ✅ |
| playit.gg | ✅ | not needed |

Up to **6 players**, host included.

> 🏠 **All in the same house?** Skip playit.gg. Click **Host a game**, and the game shows the address for the others to type in.

---

## 1️⃣ Host: set up playit.gg (only once)

1. On the PC you play on, go to **[playit.gg/download](https://playit.gg/download)** and click **Windows**.
2. Open the file you downloaded and run playit.
3. playit gives you a link. Open it, then make an account or log in.
4. Follow the page to connect this PC to your account. playit may call your PC an "agent".
5. On the playit website, open **Tunnels** and make a new tunnel.
6. Fill it in like this. Leave anything not listed as it is.

   | Setting | What to put |
   |:--|:--|
   | Tunnel type | **UDP (protocol)** |
   | Port count | **1** |
   | Computer or agent | the PC you just connected |
   | Local address, if it asks | **127.0.0.1** |
   | Local port | **7777** |

7. Click **Create tunnel**.
8. Click **Copy address**. It looks something like `name.ply.gg:12345`. The number at the end is part of it.

> ⚠️ Send the address only to people you want in your game. Don't post it in public.

---

## 2️⃣ Every time you play

### Host

1. Start **playit** and leave it running.
2. Start Hollow Ridge 4x4 and click **Play together**.
3. Type your name and click **Host a game**.
4. Send your friends the playit address.
5. Keep the game **and** playit open. If you close either one, everyone drops out.

### Friends

1. Copy the address the host sent you.
2. Start Hollow Ridge 4x4 and click **Play together**.
3. Type your name.
4. Click **Paste address**, then **Join**.

Your own save is not touched when you join.

---

## 🔧 If it does not work

| What you see | What to do |
|:--|:--|
| *Found the address, but no answer from the game* | **Host:** is playit running? Did you click **Host a game**? Is the tunnel **UDP** with local port **7777**? |
| The address is not found | Copy it again, with the number after the colon |
| *You have version … and the host has …* | Update the game on both PCs |
| *That game is full* | 6 players are already in |
| Map packs are missing or different | Everyone needs the same map packs switched on |
| **Host** sees *Nobody can join yet* | Another program uses port 7777. Close it or restart the PC, then host again |
| playit only offers paid tunnels | You picked a game's name. Pick plain **UDP (protocol)** |

Still stuck? On the **Play together** page, click **Copy report** and send that text to the host.

---

<sub>playit.gg is a separate service and not part of Hollow Ridge 4x4. Its buttons may look a little different after an update.</sub>
