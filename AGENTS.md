# Working on DOS

Work only in spencezero12/DOS. Check the upstream ref and read DEVELOPMENT.md before editing. Use short English Conventional Commits on feature/*, fix/* or release/* against develop. Test before integration. Never force push. Obtain owner approval for main, stable publication, destructive operations, branch deletion, license or administrative changes.

Target CraftOS on CC:Tweaked 1.116.1 (Fabric 1.20.1). Use the Lua 5.2 subset, bit32 and yielding pcall. Modules accept the DOS context. Keep device and HTTP APIs optional. Route ordinary IO through the VFS. Do not persist secrets, evaluate downloaded text, enable inbound services by default or imply isolation from CraftOS. Use small bounded buffers and yield during CPU work. Preserve unrelated files and the original startup.

Keep source in src, seed configuration in rootfs, package sources in packages, generated files in ignored dist. Add help, an example and a test for each command. Run the build and test procedures in DEVELOPMENT.md. Check the installation budget, cold boot, upgrade and failure recovery. Update the manual, roadmap and known gaps with evidence. A release requires passing the in-game protocol plus owner approval. Mocks never certify the target.
