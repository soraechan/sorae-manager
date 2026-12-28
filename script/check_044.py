from pathlib import Path
root=Path(__file__).resolve().parents[1]
def read(path):return (root/path).read_text()
policy=read("lib/sorae_manager/module_policy.rb")
ops=read("lib/sorae_manager/extension_operations.rb")
ctl=read("app/controllers/sorae_manager/manager_controller.rb")
client=read("assets/javascripts/discourse/components/sorae-manager.gjs")
migration=read("db/migrate/20261228000008_add_manager_optional_modules.rb")
assert '"inventory"=>false, "flip"=>false, "ring"=>false, "overview"=>false' in policy
assert 'row.persisted? || @p.members.count < 10' in ops
assert 'ModulePolicy.check_staff!(p,current_user,operation,payload)' in ctl
assert 'return ExtensionPresenter.new(p).limited(current_user) unless ModulePolicy.full_read?' in ctl
assert ctl.count('raise Discourse::InvalidAccess unless ModulePolicy.full_read?')==11
assert 'amount<=v.balance' in ops and 'credit: claim.credit+credit,paid: claim.paid+paid' in ops
assert 'sm043:rung:sm044:' in ops and 'sm043:rung:sm044:' in read("lib/sorae_manager/operations.rb")
assert 'reward_snapshot' in migration and 'snapshot["amount"]*qty' in ops
assert 'scope.sum(:quantity)+qty <= cap' in ops
assert 'sm_ring_code_once' in migration and 'voided_at IS NULL' in migration
assert 'source.outcome=="keep" ? 0 : -units' in ops
assert 'fish_settle!(doc,total,method)' in ops
assert 'sync_inventory_document!(doc)' in read("lib/sorae_manager/business_operations.rb")
assert 'get limitedCanCatch' in client and 'get invNext' in client
assert 'ActiveRecord::IrreversibleMigration' in migration
assert 'result[:managed_fish]' in read("lib/sorae_manager/business_report.rb")
print("PASS 044: 16 static invariants (not runtime).")
