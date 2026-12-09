# kindcloak - a local kind lab for testing Keycloak and terraform-provider-keycloak PRs.
#
# This Makefile only dispatches to scripts/. Settings come from config/defaults.env,
# config/local.env and the command line (make up HTTP_PORT=9080).
# Reference: docs/reference/make-targets.md

SHELL := bash
.DEFAULT_GOAL := help
# Targets build on each other (kc = kc-build, kc-image, kc-deploy); never run them in
# parallel, not even with MAKEFLAGS=-j in the environment.
.NOTPARALLEL:
S := scripts

.PHONY: help
help: ## Show this help
	@awk 'BEGIN {FS = ":.*## "} \
	  /^##@/ {printf "\n\033[1m%s\033[0m\n", substr($$0, 5); next} \
	  /^[a-zA-Z0-9_-]+:.*## / {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@printf '\nDocumentation: docs/README.md\n'

##@ Lab
.PHONY: doctor cluster up deploy info status logs diagnose reset undeploy down clean
doctor: ## Check tools, container engine, ports and platform settings
	@$(S)/cluster.sh doctor
cluster: ## Create only the cluster, without deploying Keycloak
	@$(S)/cluster.sh up
up: ## Create the cluster and deploy Keycloak (SCENARIOS="ha tls ...")
	@$(S)/cluster.sh up
	@$(S)/keycloak.sh deploy
deploy: ## (Re)deploy Keycloak into the running cluster
	@$(S)/keycloak.sh deploy
info: ## Print URLs, credentials and the active image
	@$(S)/keycloak.sh info
status: ## Show nodes and pods
	@$(S)/cluster.sh status
logs: ## Show Keycloak logs (FOLLOW=1, TAIL=200)
	@$(S)/keycloak.sh logs
diagnose: ## Show unhealthy pods, warning events and their logs
	@$(S)/keycloak.sh diagnose
reset: ## Remove Keycloak, its database and the Terraform state; keep the cluster
	@$(S)/keycloak.sh reset
undeploy: ## Like reset, and also remove what the active scenarios installed
	@$(S)/keycloak.sh undeploy
down: ## Delete the cluster
	@$(S)/cluster.sh down
clean: down ## Delete the cluster and all local state (.kindcloak/ or KINDCLOAK_STATE)
	@$(S)/cluster.sh clean

##@ Keycloak from source
.PHONY: kc kc-build kc-image kc-deploy kc-patch kc-pr kc-release
kc: kc-build kc-image kc-deploy ## Build KEYCLOAK_SRC, make an image, run it in the cluster
kc-build: ## Build the Keycloak distribution with Maven
	@$(S)/image.sh build
kc-image: ## Build a container image from the distribution
	@$(S)/image.sh image
kc-deploy: ## Load the current image into the cluster and roll it out
	@$(S)/keycloak.sh deploy
kc-patch: ## Rebuild single modules and layer them on the image (MODULES="services")
	@$(S)/image.sh patch
	@$(S)/keycloak.sh deploy
kc-pr: ## Check out, build and deploy a Keycloak pull request (PR=12345)
	@src="$$($(S)/src.sh pr keycloak "$(PR)")" && $(MAKE) --no-print-directory kc KEYCLOAK_SRC="$$src"
kc-release: ## Go back to the released image (KEYCLOAK_IMAGE=...)
	@$(S)/image.sh release
	@$(S)/keycloak.sh deploy

##@ Terraform and the provider
.PHONY: tf-init tf-plan tf-apply tf-destroy tf tf-env provider-build provider-pr provider-testacc provider-clean
tf-init: ## Initialise TF_DIR (done automatically when needed)
	@$(S)/tf.sh init
tf-plan: ## terraform plan in TF_DIR (PROVIDER=local uses your build)
	@$(S)/tf.sh plan
tf-apply: ## terraform apply in TF_DIR
	@$(S)/tf.sh apply -auto-approve
tf-destroy: ## terraform destroy in TF_DIR
	@$(S)/tf.sh destroy -auto-approve
tf: ## Any other Terraform command (ARGS="state list")
	@$(S)/tf.sh $(ARGS)
tf-env: ## Print the environment for running Terraform yourself
	@$(S)/tf.sh env
provider-build: ## Build the provider from PROVIDER_SRC for PROVIDER=local
	@$(S)/provider.sh build
provider-pr: ## Check out and build a provider pull request (PR=1234)
	@src="$$($(S)/src.sh pr provider "$(PR)")" && $(MAKE) --no-print-directory provider-build PROVIDER_SRC="$$src"
provider-testacc: ## Run the provider's acceptance tests (TESTARGS="-run TestAcc...")
	@$(S)/provider.sh testacc
provider-clean: ## Remove the local provider build
	@$(S)/provider.sh clean

##@ Development of kindcloak itself
.PHONY: lint smoke
lint: ## Run the static checks that CI runs
	@$(S)/lint.sh
smoke: ## Check that the running lab answers
	@$(S)/smoke.sh
