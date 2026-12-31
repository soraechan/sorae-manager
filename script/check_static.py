from pathlib import Path
import re, subprocess, tempfile, json
import yaml

ROOT=Path(__file__).resolve().parent.parent
read=lambda f:(ROOT/f).read_text()
checks=0
def check(ok, msg):
    global checks
    if not ok: raise AssertionError(msg)
    checks+=1

# JS parse after extracting template and removing decorators. Not an Ember compiler.
for file in ROOT.glob("assets/javascripts/discourse/**/*"):
    if file.suffix not in {".js",".gjs"}:continue
    text=file.read_text()
    if file.suffix==".gjs":
        template=re.search(r"<template>([\s\S]*)</template>",text)
        check(template is not None, f"{file.name}: template exists")
        blocks=[]
        for match in re.finditer(r"\{\{([#/])(if|unless|each|let)\b[^}]*\}\}",template.group(1)):
            typ,name=match.groups()
            if typ=="#":blocks.append(name)
            else:
                check(bool(blocks) and blocks.pop()==name,f"{file.name}: mismatched template {name}")
        check(not blocks, f"{file.name}: blocks closed")
        text=re.sub(r"<template>[\s\S]*</template>","",text)
    text=re.sub(r"@(tracked|action)\s+","",text)
    with tempfile.NamedTemporaryFile(suffix=".mjs",mode="w") as f:
        f.write(text);f.flush()
        subprocess.run(["node","--check",f.name],check=True)
    check(True, f"{file.name}: parse")
for path in ROOT.glob("config/**/*.yml"):
    yaml.safe_load(path.read_text());check(True, f"{path.name}: valid YAML")

ops=read("lib/sorae_manager/operations.rb")+"\n"+read("lib/sorae_manager/business_operations.rb")+"\n"+read("lib/sorae_manager/extension_operations.rb")
controller=read("app/controllers/sorae_manager/manager_controller.rb")
migration="\n".join(p.read_text() for p in sorted((ROOT/"db/migrate").glob("*.rb")))
client=read("assets/javascripts/discourse/components/sorae-manager.gjs")
actions=re.search(r"ACTIONS = %w\[([\s\S]+?)\]",ops).group(1).split()
for a in actions:
    check(f"def {a}\n" in ops,f"service missing {a}")
    # The batch registration workflow is owned by the Live component, which calls the Manager endpoint.
    if a == "receive_competition_batch":
        check('"paid_now" => false' in ops and 'event.with_lock do' in ops, "cross-plugin batch safeguards")
    else:
        check(f'case "{a}"' in client or f'"{a}"' in client,f"client missing {a}")
for f in ROOT.glob("app/models/sorae_manager/*.rb"):
    table=re.search(r'self.table_name = "([^"]+)"',f.read_text()).group(1)
    check(f"create_table :{table}" in migration,f"table missing: {table}")
check("ALTER TABLE sorae_tournaments" not in migration and "add_reference :sorae_tournaments" not in migration,"Live schema unchanged")
check("current_user.id" in controller and "accessible_ponds.find" in controller,"owner scoping exists")
check("GroupUser.exists?" in read("plugin.rb") and "return true if user.admin?" in read("plugin.rb"),"owner group gate and admin access exist")
check("p.with_lock" in controller and "p.revision == revision.to_i" in controller and "fingerprint" in controller,"lock/retry checks exist")
check("unit_price: product.price" in ops and "unit_price: plan.price" in ops,"snapshot prices")
check("sm_request_once" in migration and "sm_one_open_visit" in migration,"unique database indexes")
check("private, no-store" in controller,"privacy header")
print(f"PASS: {checks} offline structure/syntax assertions (not Rails or Ember runtime).")
