# Changelog

## [19.0.0](https://github.com/zachreborn/terraform-modules/compare/v18.1.0...v19.0.0) (2026-12-28)


### ⚠ BREAKING CHANGES

* **stack-set:** add guarded instance adoption ([#564](https://github.com/zachreborn/terraform-modules/issues/564))
* **scheduler:** Existing external-role callers must set `create_target_role = false` alongside `target_role_arn`. Supplying an ARN no longer implicitly selects external ownership. The non-nullable boolean defaults to true; explicit null uses that default, not an automatic mode.

### Features

* **stack-set:** add guarded instance adoption ([#564](https://github.com/zachreborn/terraform-modules/issues/564)) ([c188928](https://github.com/zachreborn/terraform-modules/commit/c188928a5c87472851e634380c0fea39a2a4eb9e))


### Bug Fixes

* **scheduler:** make role ownership explicit ([#588](https://github.com/zachreborn/terraform-modules/issues/588)) ([4979b1a](https://github.com/zachreborn/terraform-modules/commit/4979b1a455e4afc21c21fb30f3440694b51c6315))

## [18.1.0](https://github.com/zachreborn/terraform-modules/compare/v18.0.0...v18.1.0) (2026-12-14)


### Features

* **aws_backup_organization_tiered:** tag-based tiered org backup (DDT-2160) ([#521](https://github.com/zachreborn/terraform-modules/issues/521)) ([aca7387](https://github.com/zachreborn/terraform-modules/commit/aca73876aade5d4366302a3a06f1f7987de083bf))
* **s3/bucket:** add kms_master_key_id for an existing KMS key ([#536](https://github.com/zachreborn/terraform-modules/issues/536)) ([8b9a025](https://github.com/zachreborn/terraform-modules/commit/8b9a025d59062978adb40593b0517db343e76d50))
* **scalr:** wire v3.20.0 attributes through the root module ([#532](https://github.com/zachreborn/terraform-modules/issues/532)) ([255acd5](https://github.com/zachreborn/terraform-modules/commit/255acd53e4f259ce4db22094d6d92aaa605da6ef))


### Bug Fixes

* **aws/api_gateway/rest_api:** create_before_destroy on deployment ([#552](https://github.com/zachreborn/terraform-modules/issues/552)) ([b19b622](https://github.com/zachreborn/terraform-modules/commit/b19b622cb94aef84abf01a7898004d792c33bc3e))

## [18.0.0](https://github.com/zachreborn/terraform-modules/compare/v17.6.0...v18.0.0) (2026-10-29)


### ⚠ BREAKING CHANGES

* **aws/ram:** support list of resource ARNs for multi-resource shares ([#483](https://github.com/zachreborn/terraform-modules/issues/483))
* **apigateway:** Gateway v2 now requires Terraform 1.3.0 and AWS provider 6.29.0. Previously ignored nested settings, authorizer controls, stage settings and tags now take effect; malformed or conflicting combinations are rejected. Existing singleton/keyed addresses and legacy no-op name aliases remain stable. Review the complete migration guidance and a consumer plan before adoption. The raised floors require a major release.
* **lambda:** The module requires Terraform 1.3.0 and AWS provider 6.54.0. Previously ignored stream starting-position inputs now take effect and can require replacement. Existing singleton resource identity and effective batch/enabled defaults remain stable. Review the documented source/window restrictions and consumer plan before adoption.
* **sqs:** The queue module requires Terraform 1.3.0 and AWS provider 6.8.0. Preserve encryption settings, queue names and delivery controls during adoption. The unchanged queue address and permanent key/alias moved declarations are documented. A major release is required for the toolchain floor increase.

### Features

* **apigateway:** complete gateway v2 adoption controls ([#546](https://github.com/zachreborn/terraform-modules/issues/546)) ([ae1ec27](https://github.com/zachreborn/terraform-modules/commit/ae1ec27ae5734eae6a9ca58c41b94941faf7f380))
* **aws/ram:** support list of resource ARNs for multi-resource shares ([#483](https://github.com/zachreborn/terraform-modules/issues/483)) ([ee2b7bf](https://github.com/zachreborn/terraform-modules/commit/ee2b7bf42b099d10e6a22515d02a3745bc5e9011))
* **lambda:** complete event source mapping controls ([#545](https://github.com/zachreborn/terraform-modules/issues/545)) ([9db3226](https://github.com/zachreborn/terraform-modules/commit/9db3226ab84862a09814b803ae12ed97be34e4e4))
* **sqs:** complete queue adoption controls ([#544](https://github.com/zachreborn/terraform-modules/issues/544)) ([c2920cb](https://github.com/zachreborn/terraform-modules/commit/c2920cb63dbd91ddf501951d5e20dab37e7ea2fd))

## [17.6.0](https://github.com/zachreborn/terraform-modules/compare/v17.5.0...v17.6.0) (2026-10-28)


### Features

* **dynamodb:** add keyed table module ([#543](https://github.com/zachreborn/terraform-modules/issues/543)) ([3b2e588](https://github.com/zachreborn/terraform-modules/commit/3b2e5880512a7ed0c010eb9ce5804de6d96cc2ec))

## [17.5.0](https://github.com/zachreborn/terraform-modules/compare/v17.4.0...v17.5.0) (2026-10-28)


### Features

* **kms:** add multi_region variable and output ([#535](https://github.com/zachreborn/terraform-modules/issues/535)) ([cb19d1e](https://github.com/zachreborn/terraform-modules/commit/cb19d1e8bb65477ce9f30e9482ce478ca0b6b1dd))

## [17.4.0](https://github.com/zachreborn/terraform-modules/compare/v17.3.0...v17.4.0) (2026-10-20)


### Features

* **scalr:** add Datadog, Docker, and Wiz integration modules ([#529](https://github.com/zachreborn/terraform-modules/issues/529)) ([7fe00c6](https://github.com/zachreborn/terraform-modules/commit/7fe00c60ef7c45f9da438a541514d4ecc700de6d))
* **scalr:** add module test configuration modules and OCI module sources ([#530](https://github.com/zachreborn/terraform-modules/issues/530)) ([a92b85c](https://github.com/zachreborn/terraform-modules/commit/a92b85c6becaafb12ba29b589a35c2f90f790431))
* **scalr:** add workspace remote state consumer module and v3.20.0 argument updates ([#528](https://github.com/zachreborn/terraform-modules/issues/528)) ([9d81f96](https://github.com/zachreborn/terraform-modules/commit/9d81f96fb2ccae3e2cdaf327333eac42a24ba1fc))

## [17.3.0](https://github.com/zachreborn/terraform-modules/compare/v17.2.0...v17.3.0) (2026-10-18)


### Features

* **iam:** add standalone instance profile module ([#526](https://github.com/zachreborn/terraform-modules/issues/526)) ([3d326f9](https://github.com/zachreborn/terraform-modules/commit/3d326f952e4f889a5db46f880f2fb1828a1b6e82))

## [17.2.0](https://github.com/zachreborn/terraform-modules/compare/v17.1.0...v17.2.0) (2026-10-18)


### Features

* **aws/api_gateway/rest_api:** nest resources via parent_resource_key ([#524](https://github.com/zachreborn/terraform-modules/issues/524)) ([2dc970a](https://github.com/zachreborn/terraform-modules/commit/2dc970a1a5048bf4c86a9fd0020ac509ec748c20))

## [17.1.0](https://github.com/zachreborn/terraform-modules/compare/v17.0.0...v17.1.0) (2026-10-08)


### Features

* **amplify:** allow branches without a custom domain (skip aws_amplify_domain_association) ([#518](https://github.com/zachreborn/terraform-modules/issues/518)) ([e3a9d03](https://github.com/zachreborn/terraform-modules/commit/e3a9d03ca3b3727af5a892a843d4ebaa8aa88556))

## [17.0.0](https://github.com/zachreborn/terraform-modules/compare/v16.4.0...v17.0.0) (2026-09-30)


### ⚠ BREAKING CHANGES

* **identity_center:** allow underscore account labels ([#511](https://github.com/zachreborn/terraform-modules/issues/511))

### Features

* **identity_center:** allow underscore account labels ([#511](https://github.com/zachreborn/terraform-modules/issues/511)) ([664d99a](https://github.com/zachreborn/terraform-modules/commit/664d99af819b82d1e6894e6831090833a1281cbe))

## [16.4.0](https://github.com/zachreborn/terraform-modules/compare/v16.3.0...v16.4.0) (2026-09-26)


### Features

* **aws/vpc:** output subnet ARNs for all subnet tiers ([#491](https://github.com/zachreborn/terraform-modules/issues/491)) ([3b4d9dd](https://github.com/zachreborn/terraform-modules/commit/3b4d9dd2bfa23369b679b2017eb1dcb77b6e511b))

## [16.3.0](https://github.com/zachreborn/terraform-modules/compare/v16.2.0...v16.3.0) (2026-09-25)


### Features

* **eventbridge_scheduler:** add new module wrapping aws_scheduler_schedule ([#506](https://github.com/zachreborn/terraform-modules/issues/506)) ([23fa0cb](https://github.com/zachreborn/terraform-modules/commit/23fa0cb5dc0d834a5eba8fc701ea3b7b05bde964))

## [16.2.0](https://github.com/zachreborn/terraform-modules/compare/v16.1.1...v16.2.0) (2026-09-25)


### Features

* **lambda:** add tags, vpc_config, more outputs, and optional package defaults ([#505](https://github.com/zachreborn/terraform-modules/issues/505)) ([329d4ed](https://github.com/zachreborn/terraform-modules/commit/329d4ed80cc2b6f0412df38952570577d6ee25af))

## [16.1.1](https://github.com/zachreborn/terraform-modules/compare/v16.1.0...v16.1.1) (2026-09-22)


### Bug Fixes

* **organizations:** validate account/OU tag characters at plan time ([#499](https://github.com/zachreborn/terraform-modules/issues/499)) ([c12efc7](https://github.com/zachreborn/terraform-modules/commit/c12efc7bd1886e177b13191d4c6eef76e8048ef1))

## [16.1.0](https://github.com/zachreborn/terraform-modules/compare/v16.0.0...v16.1.0) (2026-09-19)


### Features

* **sagemaker,glue:** add Glue catalog database and SageMaker domain/user profile modules ([#357](https://github.com/zachreborn/terraform-modules/issues/357)) ([e50f2a8](https://github.com/zachreborn/terraform-modules/commit/e50f2a8d3411417a0ed0a3183d9cc85ccd8f8aec))

## [16.0.0](https://github.com/zachreborn/terraform-modules/compare/v15.3.0...v16.0.0) (2026-09-17)


### ⚠ BREAKING CHANGES

* **vpc:** modernize vpc module for AGENTS.md compliance ([#433](https://github.com/zachreborn/terraform-modules/issues/433))

### Features

* **vpc:** modernize vpc module for AGENTS.md compliance ([#433](https://github.com/zachreborn/terraform-modules/issues/433)) ([d8e9280](https://github.com/zachreborn/terraform-modules/commit/d8e9280fd0826926482733d24a5e9f678ca0c277))

## [15.3.0](https://github.com/zachreborn/terraform-modules/compare/v15.2.0...v15.3.0) (2026-09-17)


### Features

* **drs:** add AWS Elastic Disaster Recovery module ([#493](https://github.com/zachreborn/terraform-modules/issues/493)) ([fc8716a](https://github.com/zachreborn/terraform-modules/commit/fc8716a90244370d25363514a614743f6e1c92bc))

## [15.2.0](https://github.com/zachreborn/terraform-modules/compare/v15.1.0...v15.2.0) (2026-08-28)


### Features

* **aws/cloudtrail:** customizable S3 lifecycle transitions and noncurrent version expiration ([#484](https://github.com/zachreborn/terraform-modules/issues/484)) ([c0f0eb6](https://github.com/zachreborn/terraform-modules/commit/c0f0eb66336e35efdc2792d258c2090069421376))

## [15.1.0](https://github.com/zachreborn/terraform-modules/compare/v15.0.0...v15.1.0) (2026-08-24)


### Features

* **waf:** support captcha/challenge rule actions ([#481](https://github.com/zachreborn/terraform-modules/issues/481)) ([2719fa6](https://github.com/zachreborn/terraform-modules/commit/2719fa630f66ddf83c27ec401312a888bf3a413c))

## [15.0.0](https://github.com/zachreborn/terraform-modules/compare/v14.6.1...v15.0.0) (2026-08-19)


### ⚠ BREAKING CHANGES

* **identity_center/permission_set:** retype target_accounts as map(string) ([#478](https://github.com/zachreborn/terraform-modules/issues/478))

### Bug Fixes

* **identity_center/permission_set:** retype target_accounts as map(string) ([#478](https://github.com/zachreborn/terraform-modules/issues/478)) ([5b56b90](https://github.com/zachreborn/terraform-modules/commit/5b56b9046b2f9710552f835645c5d702e84778ca))

## [14.6.1](https://github.com/zachreborn/terraform-modules/compare/v14.6.0...v14.6.1) (2026-08-18)


### Bug Fixes

* **lb,waf:** add per-listener target_group_key and fix WAF captcha_config provider bug ([#445](https://github.com/zachreborn/terraform-modules/issues/445)) ([12fac8f](https://github.com/zachreborn/terraform-modules/commit/12fac8fdceef8f54656a64d77ee05b96003f5f48))

## [14.6.0](https://github.com/zachreborn/terraform-modules/compare/v14.5.1...v14.6.0) (2026-08-18)


### Features

* **directconnect:** add connection, gateway, and transit VIF modules ([#444](https://github.com/zachreborn/terraform-modules/issues/444)) ([bfb4c6c](https://github.com/zachreborn/terraform-modules/commit/bfb4c6cd223cead8142f77f398777d003e4ed2f6))

## [14.5.1](https://github.com/zachreborn/terraform-modules/compare/v14.5.0...v14.5.1) (2026-08-17)


### Bug Fixes

* **directory_service:** ignore password changes to prevent directory replacement ([#473](https://github.com/zachreborn/terraform-modules/issues/473)) ([6de7851](https://github.com/zachreborn/terraform-modules/commit/6de785182d8f311a504590214801af69056c6221))

## [14.5.0](https://github.com/zachreborn/terraform-modules/compare/v14.4.0...v14.5.0) (2026-08-01)


### Features

* Add Direct Connect and Cloud WAN VPN Attachment modules ([#266](https://github.com/zachreborn/terraform-modules/issues/266)) ([deb8721](https://github.com/zachreborn/terraform-modules/commit/deb8721bfcde6658138fab77d2afe74795fa482e))

## [14.4.0](https://github.com/zachreborn/terraform-modules/compare/v14.3.0...v14.4.0) (2026-08-01)


### Features

* **secrets_manager:** add AWS Secrets Manager module ([#372](https://github.com/zachreborn/terraform-modules/issues/372)) ([e0d68a4](https://github.com/zachreborn/terraform-modules/commit/e0d68a40c7f5cc807f53bd349b78884656a61d3e))

## [14.3.0](https://github.com/zachreborn/terraform-modules/compare/v14.2.0...v14.3.0) (2026-07-29)


### Features

* **aws/managed_prefix_list:** add managed prefix list module ([#237](https://github.com/zachreborn/terraform-modules/issues/237)) ([9552df2](https://github.com/zachreborn/terraform-modules/commit/9552df2b52e76187c677794acd988b30cf771072))

## [14.2.0](https://github.com/zachreborn/terraform-modules/compare/v14.1.0...v14.2.0) (2026-07-29)


### Features

* **storage_gateway:** add Storage Gateway File Gateway module ([#367](https://github.com/zachreborn/terraform-modules/issues/367)) ([5a76741](https://github.com/zachreborn/terraform-modules/commit/5a767415d78c53864b19c402bd678334f7228c88))

## [14.1.0](https://github.com/zachreborn/terraform-modules/compare/v14.0.0...v14.1.0) (2026-07-28)


### Features

* **fsx_ontap:** add FSx for NetApp ONTAP module ([#368](https://github.com/zachreborn/terraform-modules/issues/368)) ([fe35c3d](https://github.com/zachreborn/terraform-modules/commit/fe35c3d90aa40afde8eb2c08396c50a48f1439c3))

## [14.0.0](https://github.com/zachreborn/terraform-modules/compare/v13.0.0...v14.0.0) (2026-07-28)


### ⚠ BREAKING CHANGES

* **scalr:** compose root module from environment/workspace/vcs_provider/provider_configuration submodules ([#462](https://github.com/zachreborn/terraform-modules/issues/462))

### Features

* **scalr:** compose root module from environment/workspace/vcs_provider/provider_configuration submodules ([#462](https://github.com/zachreborn/terraform-modules/issues/462)) ([4573302](https://github.com/zachreborn/terraform-modules/commit/45733023994f48de2c88ef0aa65d72c861d3c4e9))

## [13.0.0](https://github.com/zachreborn/terraform-modules/compare/v12.5.0...v13.0.0) (2026-07-27)


### ⚠ BREAKING CHANGES

* **identity_center:** `permission_set`'s `assignment_ids` output is now keyed by `<group_name>_<account_id>` instead of `<principal_id>_<account_id>`.

### Features

* **identity_center:** compose permission_set as a child module ([#458](https://github.com/zachreborn/terraform-modules/issues/458)) ([9c77d02](https://github.com/zachreborn/terraform-modules/commit/9c77d024ecc0c21914358be3edd89932bbc345bd))

## [12.5.0](https://github.com/zachreborn/terraform-modules/compare/v12.4.0...v12.5.0) (2026-07-26)


### Features

* **scalr:** expand module to full Scalr provider resource coverage ([#454](https://github.com/zachreborn/terraform-modules/issues/454)) ([6e2dd27](https://github.com/zachreborn/terraform-modules/commit/6e2dd27fed5366e0884af59d6eb1ae6d97e0f6f6))

## [12.4.0](https://github.com/zachreborn/terraform-modules/compare/v12.3.0...v12.4.0) (2026-07-24)


### Features

* **organizations:** wire delegated_admin into the organizations parent module ([#451](https://github.com/zachreborn/terraform-modules/issues/451)) ([2a332b3](https://github.com/zachreborn/terraform-modules/commit/2a332b3d8ed13a1c7b7cca4a6f309fd603eb28d3))

## [12.3.0](https://github.com/zachreborn/terraform-modules/compare/v12.2.0...v12.3.0) (2026-07-24)


### Features

* **issue-triage:** detect duplicate and similar issues before advancing ([#448](https://github.com/zachreborn/terraform-modules/issues/448)) ([6237d7f](https://github.com/zachreborn/terraform-modules/commit/6237d7f41b74c3e8b8925a0e9428b55305a4c0c6))

## [12.2.0](https://github.com/zachreborn/terraform-modules/compare/v12.1.0...v12.2.0) (2026-07-20)


### Features

* **workspaces:** add AWS WorkSpaces modules with multi-IdP support ([#373](https://github.com/zachreborn/terraform-modules/issues/373)) ([200a990](https://github.com/zachreborn/terraform-modules/commit/200a99032f3e81612ce7777ee8103ef76ff4ca25))

## [12.1.0](https://github.com/zachreborn/terraform-modules/compare/v12.0.1...v12.1.0) (2026-07-20)


### Features

* **kms:** add optional region variable for cross-Region key creation ([#439](https://github.com/zachreborn/terraform-modules/issues/439)) ([5b60b47](https://github.com/zachreborn/terraform-modules/commit/5b60b47dc5c05846318c6bbd392c30de78eec060))

## [12.0.1](https://github.com/zachreborn/terraform-modules/compare/v12.0.0...v12.0.1) (2026-07-20)


### Bug Fixes

* **ecs:** suppress Checkov CKV_AWS_224 and CKV_AWS_97 false positives on cluster and task_definition ([#437](https://github.com/zachreborn/terraform-modules/issues/437)) ([b1bddb8](https://github.com/zachreborn/terraform-modules/commit/b1bddb8aa46149c3b07ab532f572ecce576e6415))

## [12.0.0](https://github.com/zachreborn/terraform-modules/compare/v11.0.2...v12.0.0) (2026-07-15)


### ⚠ BREAKING CHANGES

* **vpc:** modules/aws/flow_logs now requires Terraform >= 1.2.0 (previously >= 1.0.0) due to its new lifecycle.precondition-based "exactly one target" validation.

### Bug Fixes

* **vpc:** gate NAT-gateway resources on IGW state ([#409](https://github.com/zachreborn/terraform-modules/issues/409)) ([2e9ebd1](https://github.com/zachreborn/terraform-modules/commit/2e9ebd18d6af2e3edd2cb459f7203716aef9471d))

## [11.0.2](https://github.com/zachreborn/terraform-modules/compare/v11.0.1...v11.0.2) (2026-07-15)


### Bug Fixes

* **amplify:** treat branches = null as empty map to prevent plan crash ([#426](https://github.com/zachreborn/terraform-modules/issues/426)) ([2e29296](https://github.com/zachreborn/terraform-modules/commit/2e2929682335cce62e5f17fe8a28313b8d7bd4b4))

## [11.0.1](https://github.com/zachreborn/terraform-modules/compare/v11.0.0...v11.0.1) (2026-07-15)


### Bug Fixes

* **cloudformation/stack_set:** reject both template_body and template_url at plan time ([#425](https://github.com/zachreborn/terraform-modules/issues/425)) ([1e13d7f](https://github.com/zachreborn/terraform-modules/commit/1e13d7f6796362cb9a934aa8d4dc954f11047c27))

## [11.0.0](https://github.com/zachreborn/terraform-modules/compare/v10.2.7...v11.0.0) (2026-07-15)


### ⚠ BREAKING CHANGES

* **cloudwatch/alarm:** type action variables as list(string) with safe defaults ([#427](https://github.com/zachreborn/terraform-modules/issues/427))

### Bug Fixes

* **cloudwatch/alarm:** type action variables as list(string) with safe defaults ([#427](https://github.com/zachreborn/terraform-modules/issues/427)) ([ca12815](https://github.com/zachreborn/terraform-modules/commit/ca12815f4445cd391ad44897ca652a2799e24a03))

## [10.2.7](https://github.com/zachreborn/terraform-modules/compare/v10.2.6...v10.2.7) (2026-07-14)


### Bug Fixes

* **aws/cloudformation/stack:** give URL form precedence over body ([#410](https://github.com/zachreborn/terraform-modules/issues/410)) ([e05561d](https://github.com/zachreborn/terraform-modules/commit/e05561d7d9ec6a82989828eba3ec21cefaf1df6a))

## [10.2.6](https://github.com/zachreborn/terraform-modules/compare/v10.2.5...v10.2.6) (2026-07-14)


### Bug Fixes

* **ec2_instance:** anchor enum regex validations for shutdown behavior and auto_recovery ([#412](https://github.com/zachreborn/terraform-modules/issues/412)) ([aebf992](https://github.com/zachreborn/terraform-modules/commit/aebf992962503d7cbd975d1b976d5e9755ff97fe))

## [10.2.5](https://github.com/zachreborn/terraform-modules/compare/v10.2.4...v10.2.5) (2026-07-14)


### Bug Fixes

* **ec2_instance:** apply auto_recovery via maintenance_options block ([#413](https://github.com/zachreborn/terraform-modules/issues/413)) ([7971c03](https://github.com/zachreborn/terraform-modules/commit/7971c03212fb0ae3277656707d4444798860a0ce))

## [10.2.4](https://github.com/zachreborn/terraform-modules/compare/v10.2.3...v10.2.4) (2026-07-14)


### Bug Fixes

* **vpc:** gate NAT routes and public association on local.enable_igw ([#415](https://github.com/zachreborn/terraform-modules/issues/415)) ([6b4d1ce](https://github.com/zachreborn/terraform-modules/commit/6b4d1ce3e727de59a4a53131a975d9552b591636))

## [10.2.3](https://github.com/zachreborn/terraform-modules/compare/v10.2.2...v10.2.3) (2026-07-14)


### Bug Fixes

* **route53:** drop trailing TXT separator on exact 255-char multiples ([#408](https://github.com/zachreborn/terraform-modules/issues/408)) ([74aae22](https://github.com/zachreborn/terraform-modules/commit/74aae228e18428a603033fe1e2ca587d1b31f2c3))

## [10.2.2](https://github.com/zachreborn/terraform-modules/compare/v10.2.1...v10.2.2) (2026-07-14)


### Bug Fixes

* **lambda:** align timeout description with actual 180 default ([#414](https://github.com/zachreborn/terraform-modules/issues/414)) ([536507e](https://github.com/zachreborn/terraform-modules/commit/536507eac0d6cd06e8bf6aec94e5539f3c09a8fd))

## [10.2.1](https://github.com/zachreborn/terraform-modules/compare/v10.2.0...v10.2.1) (2026-07-14)


### Bug Fixes

* **amplify:** widen cache_config_type validation to allow null ([#411](https://github.com/zachreborn/terraform-modules/issues/411)) ([7bbd540](https://github.com/zachreborn/terraform-modules/commit/7bbd540d12c57669ba5b531d552d46112212143e))

## [10.2.0](https://github.com/zachreborn/terraform-modules/compare/v10.1.0...v10.2.0) (2026-07-12)


### Features

* **ecs:** add AWS ECS module family ([#295](https://github.com/zachreborn/terraform-modules/issues/295)) ([3a90693](https://github.com/zachreborn/terraform-modules/commit/3a90693429b03dd87129907cd35df9ec05457409))

## [10.1.0](https://github.com/zachreborn/terraform-modules/compare/v10.0.0...v10.1.0) (2026-07-09)


### Features

* **organizations:** add four new SCPs to the organization module ([#371](https://github.com/zachreborn/terraform-modules/issues/371)) ([2a53032](https://github.com/zachreborn/terraform-modules/commit/2a530327293ae97de724bd76e96fd8d39fbd77c8))

## [10.0.0](https://github.com/zachreborn/terraform-modules/compare/v9.0.0...v10.0.0) (2026-07-08)


### ⚠ BREAKING CHANGES

* **fsx:** modernize FSx for Windows File Server module ([#366](https://github.com/zachreborn/terraform-modules/issues/366))

### Features

* **fsx:** modernize FSx for Windows File Server module ([#366](https://github.com/zachreborn/terraform-modules/issues/366)) ([fe8566a](https://github.com/zachreborn/terraform-modules/commit/fe8566aae95e816ac86798d10f3c9d3976dd58a8))

## [9.0.0](https://github.com/zachreborn/terraform-modules/compare/v8.25.0...v9.0.0) (2026-07-06)


### ⚠ BREAKING CHANGES

* **organizations:** map-based ou/account modules + composed module ([#362](https://github.com/zachreborn/terraform-modules/issues/362))

### Features

* **organizations:** map-based ou/account modules + composed module ([#362](https://github.com/zachreborn/terraform-modules/issues/362)) ([84d0e55](https://github.com/zachreborn/terraform-modules/commit/84d0e55b7669143813d652774e33704f679b9809))

## [8.25.0](https://github.com/zachreborn/terraform-modules/compare/v8.24.0...v8.25.0) (2026-07-06)


### Features

* **organizations:** add opt-in Region-restriction SCP to organization module ([#360](https://github.com/zachreborn/terraform-modules/issues/360)) ([55f2f25](https://github.com/zachreborn/terraform-modules/commit/55f2f252500855a7308a387b8e7d2437e425e784))

## [8.24.0](https://github.com/zachreborn/terraform-modules/compare/v8.23.0...v8.24.0) (2026-07-04)


### Features

* **security-hub:** support AWS Security Hub 2026 changes (CSPM + unified v2) ([#352](https://github.com/zachreborn/terraform-modules/issues/352)) ([b1a4f95](https://github.com/zachreborn/terraform-modules/commit/b1a4f952e82a363880019c2691499aa1b6c76277))

## [8.23.0](https://github.com/zachreborn/terraform-modules/compare/v8.22.0...v8.23.0) (2026-06-30)


### Features

* **ssm_domain_join:** add module for automated AD domain join via SSM ([#325](https://github.com/zachreborn/terraform-modules/issues/325)) ([adbd56c](https://github.com/zachreborn/terraform-modules/commit/adbd56c1b9483f06c826a03d246305ed75d829b8))

## [8.22.0](https://github.com/zachreborn/terraform-modules/compare/v8.21.0...v8.22.0) (2026-06-30)


### Features

* **datadog:** add integrations modules ([#344](https://github.com/zachreborn/terraform-modules/issues/344)) ([d5c3e32](https://github.com/zachreborn/terraform-modules/commit/d5c3e32d968a840a73740326a2d3600759d07ff8))
* **datadog:** add monitors modules ([#342](https://github.com/zachreborn/terraform-modules/issues/342)) ([54e6caf](https://github.com/zachreborn/terraform-modules/commit/54e6cafca2607779e85e434de1b953868211edf3))
* **datadog:** add synthetics modules ([#343](https://github.com/zachreborn/terraform-modules/issues/343)) ([d5d0d00](https://github.com/zachreborn/terraform-modules/commit/d5d0d00517473b078a7305ced32d8e350a198c1d))

## [8.21.0](https://github.com/zachreborn/terraform-modules/compare/v8.20.3...v8.21.0) (2026-06-26)


### Features

* **datadog:** add real user monitoring (RUM) modules ([#340](https://github.com/zachreborn/terraform-modules/issues/340)) ([689ea5b](https://github.com/zachreborn/terraform-modules/commit/689ea5b285f0244897318c950805a66267ce4670))

## [8.20.3](https://github.com/zachreborn/terraform-modules/compare/v8.20.2...v8.20.3) (2026-06-23)


### Bug Fixes

* **organizations/organization:** prefix file() paths with ${path.module}/ ([#334](https://github.com/zachreborn/terraform-modules/issues/334)) ([492f177](https://github.com/zachreborn/terraform-modules/commit/492f177c22bb8d0fccfcfff57dec44fb3fbacf5f))

## [8.20.2](https://github.com/zachreborn/terraform-modules/compare/v8.20.1...v8.20.2) (2026-06-23)


### Bug Fixes

* **aws_backup:** render org backup policy inline to fix file() path error ([#329](https://github.com/zachreborn/terraform-modules/issues/329)) ([0b07035](https://github.com/zachreborn/terraform-modules/commit/0b0703598e5f4704f13c8b7f7a600fda938374cd))

## [8.20.1](https://github.com/zachreborn/terraform-modules/compare/v8.20.0...v8.20.1) (2026-06-16)


### Bug Fixes

* **aws_backup:** use set(string) for organization_backup_plan for_each ([#323](https://github.com/zachreborn/terraform-modules/issues/323)) ([a09502b](https://github.com/zachreborn/terraform-modules/commit/a09502bafa95684d3f45ce9c646311ff0f9f1dc7))

## [8.20.0](https://github.com/zachreborn/terraform-modules/compare/v8.19.1...v8.20.0) (2026-06-15)


### Features

* **cloudformation/stack_set:** add stack_set_instance_region variable to stack set instance ([#316](https://github.com/zachreborn/terraform-modules/issues/316)) ([da78e71](https://github.com/zachreborn/terraform-modules/commit/da78e714646661e768754ce74df9434300b8abfe))

## [8.19.1](https://github.com/zachreborn/terraform-modules/compare/v8.19.0...v8.19.1) (2026-06-14)


### Bug Fixes

* **amplify:** replace deprecated data.aws_region.current.id with .region ([#309](https://github.com/zachreborn/terraform-modules/issues/309)) ([190f2da](https://github.com/zachreborn/terraform-modules/commit/190f2daf6ef1f532c141c783ef11266ec6d040fa))

## [8.19.0](https://github.com/zachreborn/terraform-modules/compare/v8.18.0...v8.19.0) (2026-06-14)


### Features

* **s3:** modernize bucket server-side encryption options ([#305](https://github.com/zachreborn/terraform-modules/issues/305)) ([a1bba3d](https://github.com/zachreborn/terraform-modules/commit/a1bba3d423431c1411ad7388b6957ccd1078cf00))

## [8.18.0](https://github.com/zachreborn/terraform-modules/compare/v8.17.0...v8.18.0) (2026-06-14)


### Features

* **iam:** add policy name lookup to user_policy_attachment ([#301](https://github.com/zachreborn/terraform-modules/issues/301)) ([422e714](https://github.com/zachreborn/terraform-modules/commit/422e714661c013591d64cbfad9b50ed88dc40c48))

## [8.17.0](https://github.com/zachreborn/terraform-modules/compare/v8.16.0...v8.17.0) (2026-06-14)


### Features

* add Zscaler ZPA App Connector vendor module ([#208](https://github.com/zachreborn/terraform-modules/issues/208)) ([c0215ab](https://github.com/zachreborn/terraform-modules/commit/c0215ab0ffcf414146971b7f887b4af232886d8e))
* **identity_center:** add group_memberships output and make groups description optional ([#279](https://github.com/zachreborn/terraform-modules/issues/279)) ([5479839](https://github.com/zachreborn/terraform-modules/commit/5479839dec9cf927aba3a4dbe405f7a50729f8bf))


### Bug Fixes

* **aws/amplify:** suppress perpetual basic_auth_credentials diff via lifecycle.ignore_changes ([#288](https://github.com/zachreborn/terraform-modules/issues/288)) ([73acff0](https://github.com/zachreborn/terraform-modules/commit/73acff0fb3e0d3e45aa3322baadcf10b9d94234c))
* correct terraform-docs auto-commit guidance in skill and AGENTS.md ([#293](https://github.com/zachreborn/terraform-modules/issues/293)) ([3d5e186](https://github.com/zachreborn/terraform-modules/commit/3d5e186e8e23f92334c7d5e73f070c7dcb7bdd57))

## Changelog

All notable changes to this repository are documented in this file.

From `v8.16.0` onward this file is maintained automatically by
[release-please](https://github.com/googleapis/release-please) from
[Conventional Commit](https://www.conventionalcommits.org/) history: each
qualifying merge to `main` updates the open **Release PR**, and merging that PR
cuts the next `vX.Y.Z` tag and publishes the GitHub Release. Do not edit past
release entries by hand — release-please prepends new entries on each release.

For the release/versioning rules (bump mapping, tag prefix, milestone
reconciliation, and the manual fallback), see
[`AGENTS.md` § Release & Tag Strategy](./AGENTS.md#release--tag-strategy).

Releases tagged before this automation was introduced (up to and including
`v8.16.0`) are recorded in the
[GitHub Releases](https://github.com/zachreborn/terraform-modules/releases)
list rather than in this file.
