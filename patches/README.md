# Patches

The dirs `lua`, `sql`, `c++`, `js` and `other` are copies of other repos. Copying them again
overwrites the fixes made here, mostly SQL for the latest AzerothCore. These patches put the
fixes back, one patch per repo.

`run_all.sh` and `run_all.ps1`, which update the copies, do this as their last step. By hand, run
this from the root of the repo:

```
./patches/apply_patches.sh        # Linux
.\patches\apply_patches.ps1       # Windows
```

Running it twice is fine, a patch that is already applied is skipped. `-n` only shows what would
happen, and a name (`lua-battlepass`) applies only that repo's patch.

## When a patch does not fit

The other repo changed the same lines. That patch changes nothing, the rest are applied. If they
fixed the same thing, delete the patch. Otherwise write it again.

## Writing a patch

The patch is the difference between the untouched copy and the fixed one, here for `lua-battlepass`:

```
./patches/apply_patches.sh -R lua-battlepass      # only if its patch is applied now
git add lua/lua-battlepass                        # the untouched copy
./patches/apply_patches.sh lua-battlepass         # only if you took it out above
# make the fix, and run git add -N on new files
git diff --full-index --output=patches/lua/lua-battlepass.patch -- lua/lua-battlepass
```
