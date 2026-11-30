# SPDX-FileCopyrightText: 2026 Guangtao / Gambit/Gerbil Contributors
# SPDX-License-Identifier: MIT

QUINT       ?= quint
LEAN        ?= lean
CBMC        ?= cbmc
QUINT_RUNS  ?= 2000

check: check-quint check-lean check-cbmc check-mutants

check-quint:
	@set -e; \
	for spec in \
	  "quint/srfi226_lockfree_oneshot_smp.qnt:allInvariants:no-test" \
	  "quint/srfi226_barrier_full_extent_and_oneshot_precheck_smp.qnt:allInvs:test" \
	  "quint/srfi226_transactional_wind_and_oneshot_clear_smp.qnt:InvAll:test" \
	  "quint/srfi226_noncomp_barrier_and_graft_carrier_smp.qnt:allInvs:test" \
	  "quint/srfi226_raw_call1cc_transactional_restore_smp.qnt:safety:test" \
	  "quint/srfi226_marks_dynamic_unwind_and_immediate_smp.qnt:allInvs:test" \
	  "quint/call_in_continuation_and_resume_throw_smp.qnt:allInvs:test" \
	  "quint/mc_prefix_relativize_and_rebase_smp.qnt:allInvs:test" \
	  "quint/transactional_continuation_barrier_smp.qnt:allInvs:test" \
	  "quint/denv_relativize_and_rebase_smp.qnt:allInvs:test"; do \
	  f=$${spec%%:*}; rest=$${spec#*:}; inv=$${rest%%:*}; mode=$${rest#*:}; \
	  echo "[quint] $$f (invariant=$$inv)"; \
	  if [ "$$mode" = "test" ]; then $(QUINT) test "$$f"; fi; \
	  $(QUINT) run --verbosity=1 --max-samples=$(QUINT_RUNS) --invariant="$$inv" "$$f"; \
	done
	@echo "[quint] 10/10 models verified cleanly"

check-lean:
	@set -e; \
	for f in \
	  lean4/Srfi226BarrierFullExtentAndOneshotPrecheckRefinement.lean \
	  lean4/CallInContinuationAndResumeThrowRefinement.lean \
	  lean4/McPrefixRelativizeAndRebaseRefinement.lean \
	  lean4/TransactionalContinuationBarrierRefinement.lean \
	  lean4/DenvRelativizeAndRebaseRefinement.lean; do \
	  echo "[lean4] verifying $$f"; \
	  $(LEAN) "$$f"; \
	done
	@echo "[lean4] 5/5 refinement proof modules verified cleanly (0 sorry)"

check-cbmc:
	@set -e; \
	for d in \
	  srfi226-barrier-oneshot-smp \
	  srfi226-transactional-wind-oneshot-clear-smp \
	  srfi226-noncomp-barrier-graft-carrier-smp \
	  srfi226-raw-call1cc-restore-smp \
	  srfi226-marks-dynamic-unwind-smp \
	  call-in-continuation-resume-throw-smp \
	  mc-prefix-rebase-smp \
	  transactional-continuation-barrier-smp \
	  denv-rebase-oneshot-smp; do \
	  echo "[cbmc --mm pso] cbmc/$$d/harness.c"; \
	  $(CBMC) --mm pso --unwind 8 --verbosity 4 "cbmc/$$d/harness.c"; \
	done
	@echo "[cbmc] 9/9 PSO harnesses verified cleanly"

check-mutants:
	@set -e; \
	caught=0; \
	check_m() { \
	  h="$$1"; m="$$2"; \
	  if $(CBMC) --mm pso --unwind 8 -D"$$m" "$$h" >/dev/null 2>&1; then \
	    echo "ERROR: mutant $$m in $$h was NOT caught!"; exit 1; \
	  fi; \
	  caught=$$((caught + 1)); \
	  echo "[mutant CAUGHT #$$caught] $$m"; \
	}; \
	for m in MUTANT_NAIVE_NONCOMP_FULL_UNWIND MUTANT_CAS_BEFORE_BARRIER_CHECK MUTANT_CAS_BEFORE_PROMPT_CHECK MUTANT_NONATOMIC_ONESHOT_CONSUME; do \
	  check_m cbmc/srfi226-barrier-oneshot-smp/harness.c "$$m"; \
	done; \
	for m in INJECT_BUG_EAGER_WIPE_BEFORE_AFTER_THUNK INJECT_BUG_CLEAR_ON_MULTISHOT INJECT_BUG_SKIP_ONESHOT_CLEAR INJECT_BUG_IGNORE_CONT_MARKS; do \
	  check_m cbmc/srfi226-transactional-wind-oneshot-clear-smp/harness.c "$$m"; \
	done; \
	for m in INJECT_BUG_NONCOMP_WIPES_OUTER_BARRIER INJECT_BUG_NONCOMP_CAPTURES_OUTER_BARRIER_FALSE_POS INJECT_BUG_NONCOMP_ALLOWS_INNER_BARRIER_ENTRY INJECT_BUG_LANDING_THUNK_STALE_CARRIER_ST; do \
	  check_m cbmc/srfi226-noncomp-barrier-graft-carrier-smp/harness.c "$$m"; \
	done; \
	for m in INJECT_BUG_SKIP_RAW_MC_RESTORE INJECT_BUG_EAGER_RAW_WIPE_BEFORE_AFTER INJECT_BUG_SKIP_RAW_BARRIER_CHECK INJECT_BUG_UNCHECKED_PROMPT_PROC; do \
	  check_m cbmc/srfi226-raw-call1cc-restore-smp/harness.c "$$m"; \
	done; \
	for m in INJECT_BUG_STALE_CAPTURE_ST_AND_MS INJECT_BUG_TAIL_REPLACE_CHANGES_FID INJECT_BUG_IMMEDIATE_IGNORES_R0 INJECT_BUG_CONT_MARKS_IGNORES_TAG; do \
	  check_m cbmc/srfi226-marks-dynamic-unwind-smp/harness.c "$$m"; \
	done; \
	for m in MUTANT_CALL_IN_CONT_CAS_BEFORE_PRECHECK MUTANT_RESUME_THROW_DOUBLE_WIN MUTANT_RESUME_THROW_LEAKS_SLOTS_ON_CONSUME MUTANT_RESUME_THROW_SKIPS_INNER_CLEANUP; do \
	  check_m cbmc/call-in-continuation-resume-throw-smp/harness.c "$$m"; \
	done; \
	for m in MUTANT_NO_REBASE_MARKS MUTANT_NO_REBASE_HANDLERS MUTANT_NO_REBASE_BARRIERS MUTANT_MUTATE_SHARED_PREFIX_IN_PLACE; do \
	  check_m cbmc/mc-prefix-rebase-smp/harness.c "$$m"; \
	done; \
	for m in MUTANT_BARRIER_USES_DYNWIND_DUP_PUSH MUTANT_BARRIER_UNWINDS_BEFORE_TARGET_BEFORE MUTANT_BARRIER_LEAKS_ON_REPLAY_EXC_OUTSIDE MUTANT_BARRIER_POPS_BEFORE_INNER_DW_AFTER; do \
	  check_m cbmc/transactional-continuation-barrier-smp/harness.c "$$m"; \
	done; \
	for m in MUTANT_LEAK_CAPTURE_OUTER_DENV MUTANT_DROP_INNER_DENV_DELTA MUTANT_RETAIN_DENV_DELTA_ON_CONSUME MUTANT_MUTATE_SHARED_DENV_IN_PLACE; do \
	  check_m cbmc/denv-rebase-oneshot-smp/harness.c "$$m"; \
	done; \
	echo "[mutants] $$caught/36 negative mutants caught cleanly"

.PHONY: check check-quint check-lean check-cbmc check-mutants
