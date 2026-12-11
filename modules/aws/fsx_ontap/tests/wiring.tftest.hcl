mock_provider "aws" {
  mock_resource "aws_fsx_ontap_file_system" {
    defaults = {
      id                    = "fs-0123456789abcdef0"
      arn                   = "arn:aws:fsx:us-east-1:123456789012:file-system/fs-0123456789abcdef0"
      dns_name              = "management.fs-0123456789abcdef0.fsx.us-east-1.amazonaws.com"
      network_interface_ids = ["eni-0123456789abcdef0", "eni-0fedcba9876543210"]
      owner_id              = "123456789012"
      vpc_id                = "vpc-0123456789abcdef0"
    }
  }

  mock_resource "aws_fsx_ontap_storage_virtual_machine" {
    defaults = {
      id      = "svm-0123456789abcdef0"
      arn     = "arn:aws:fsx:us-east-1:123456789012:storage-virtual-machine/fs-0123456789abcdef0/svm-0123456789abcdef0"
      uuid    = "abcd1234-abcd-1234-abcd-abcd1234abcd"
      subtype = "DEFAULT"
    }
  }

  mock_resource "aws_fsx_ontap_volume" {
    defaults = {
      id                      = "fsvol-0123456789abcdef0"
      arn                     = "arn:aws:fsx:us-east-1:123456789012:volume/fs-0123456789abcdef0/fsvol-0123456789abcdef0"
      uuid                    = "efab5678-efab-5678-efab-efab5678efab"
      flexcache_endpoint_type = "NONE"
    }
  }

  mock_resource "aws_kms_key" {
    defaults = {
      id     = "1234abcd-12ab-34cd-56ef-1234567890ab"
      key_id = "1234abcd-12ab-34cd-56ef-1234567890ab"
      arn    = "arn:aws:kms:us-east-1:123456789012:key/1234abcd-12ab-34cd-56ef-1234567890ab"
    }
  }

  mock_resource "aws_kms_alias" {
    defaults = {
      id = "alias/fsx_ontap-abcd1234"
    }
  }
}

variables {
  name                = "corp-ontap"
  storage_capacity    = 2048
  deployment_type     = "MULTI_AZ_1"
  subnet_ids          = ["subnet-0a1b2c3d", "subnet-4e5f6a7b"]
  preferred_subnet_id = "subnet-0a1b2c3d"
  route_table_ids     = ["rtb-0123456789abcdef0"]
  throughput_capacity = 512
}

run "generated_kms_key_flows_to_file_system_outputs" {
  command = plan

  assert {
    condition     = length(module.kms_key) == 1
    error_message = "Expected the kms child module to be instantiated by default."
  }

  assert {
    condition     = output.kms_key_arn == module.kms_key[0].arn
    error_message = "Expected the module's kms_key_arn output to reuse the kms child module's arn output."
  }

  assert {
    condition     = output.kms_key_id == module.kms_key[0].key_id
    error_message = "Expected the module's kms_key_id output to reuse the kms child module's key_id output."
  }
}

run "file_system_attributes_flow_to_outputs" {
  command = plan

  assert {
    condition     = output.id == "fs-0123456789abcdef0"
    error_message = "Expected the id output to expose the file system's id attribute."
  }

  assert {
    condition     = output.arn == "arn:aws:fsx:us-east-1:123456789012:file-system/fs-0123456789abcdef0"
    error_message = "Expected the arn output to expose the file system's arn attribute."
  }

  assert {
    condition     = output.dns_name == "management.fs-0123456789abcdef0.fsx.us-east-1.amazonaws.com"
    error_message = "Expected the dns_name output to expose the file system's dns_name attribute."
  }

  assert {
    condition     = output.owner_id == "123456789012"
    error_message = "Expected the owner_id output to expose the file system's owner_id attribute."
  }

  assert {
    condition     = output.vpc_id == "vpc-0123456789abcdef0"
    error_message = "Expected the vpc_id output to expose the file system's vpc_id attribute."
  }

  # Compared via join rather than a tuple literal: the provider types this attribute as
  # list(string), which never compares equal to an HCL tuple even with identical elements.
  assert {
    condition     = join(",", output.network_interface_ids) == "eni-0123456789abcdef0,eni-0fedcba9876543210"
    error_message = "Expected the network_interface_ids output to expose the file system's network_interface_ids attribute."
  }

  assert {
    condition     = output.endpoints == aws_fsx_ontap_file_system.this.endpoints
    error_message = "Expected the endpoints output to expose the file system's endpoints attribute."
  }
}

run "byo_kms_key_bypasses_kms_module" {
  command = plan

  variables {
    create_kms_key = false
    kms_key_id     = "arn:aws:kms:us-east-1:123456789012:key/abcd1234-abcd-1234-abcd-abcd1234abcd"
  }

  assert {
    condition     = length(module.kms_key) == 0
    error_message = "Expected no kms child module instance when create_kms_key is false."
  }

  assert {
    condition     = output.kms_key_arn == "arn:aws:kms:us-east-1:123456789012:key/abcd1234-abcd-1234-abcd-abcd1234abcd"
    error_message = "Expected the caller-supplied kms_key_id to flow through as the kms_key_arn output."
  }
}

run "kms_key_settings_pass_through_to_child_module" {
  command = plan

  variables {
    kms_key_deletion_window_in_days = 10
    kms_key_enable_key_rotation     = false
    kms_key_description             = "custom description"
    kms_key_name_prefix             = "custom_prefix"
  }

  assert {
    condition     = length(module.kms_key) == 1
    error_message = "Expected the kms child module to be created with the custom settings."
  }

  assert {
    condition     = module.kms_key[0].arn != null
    error_message = "Expected the kms child module to expose a non-null arn."
  }

  # The two assertions above pass even if the parent drops all four custom settings and the
  # kms child module falls back to its own defaults. Observe the child module's own outputs
  # (added alongside this test) so a regression that stops forwarding a setting is caught.
  assert {
    condition     = module.kms_key[0].deletion_window_in_days == 10
    error_message = "Expected kms_key_deletion_window_in_days to reach the kms child module."
  }

  assert {
    condition     = module.kms_key[0].enable_key_rotation == false
    error_message = "Expected kms_key_enable_key_rotation to reach the kms child module."
  }

  assert {
    condition     = module.kms_key[0].description == "custom description"
    error_message = "Expected kms_key_description to reach the kms child module."
  }

  assert {
    condition     = module.kms_key[0].alias_name_prefix == "alias/custom_prefix"
    error_message = "Expected kms_key_name_prefix to reach the kms child module's alias resource."
  }
}

run "kms_key_policy_defaults_to_account_root_statement_only" {
  command = plan

  assert {
    condition     = length(local.kms_key_policy_statements) == 1
    error_message = "Expected only the account-root statement when kms_key_policy_statements is unset."
  }

  assert {
    condition     = local.kms_key_policy_statements[0].Sid == "Enable IAM User Permissions"
    error_message = "Expected the account-root statement to be first in the key policy."
  }
}

run "kms_key_policy_statements_are_appended" {
  command = plan

  variables {
    kms_key_policy_statements = [
      {
        Sid       = "AllowCentralBackupAccountCopy"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::210987654321:root" }
        Action    = ["kms:Decrypt", "kms:DescribeKey"]
        Resource  = "*"
      },
      {
        Sid       = "AllowViaFsx"
        Effect    = "Allow"
        Principal = { AWS = "*" }
        Action    = "kms:Decrypt"
        Resource  = "*"
        Condition = { StringEquals = { "kms:ViaService" = "fsx.us-east-1.amazonaws.com" } }
      }
    ]
  }

  assert {
    condition     = length(local.kms_key_policy_statements) == 3
    error_message = "Expected both caller statements to be appended after the account-root statement."
  }

  assert {
    condition     = local.kms_key_policy_statements[0].Sid == "Enable IAM User Permissions"
    error_message = "Expected the account-root statement to remain first."
  }

  assert {
    condition     = local.kms_key_policy_statements[1].Sid == "AllowCentralBackupAccountCopy" && local.kms_key_policy_statements[2].Sid == "AllowViaFsx"
    error_message = "Expected caller statements to keep their order."
  }
}

run "volumes_are_wired_to_their_storage_virtual_machine" {
  command = plan

  variables {
    storage_virtual_machines = {
      smb = {
        svm_admin_password = "testpass" # gitleaks:allow
      }
    }
    volumes = {
      data = {
        storage_virtual_machine_key = "smb"
        junction_path               = "/data"
        size_in_megabytes           = 1024
      }
    }
  }

  assert {
    condition     = contains(keys(output.storage_virtual_machine_ids), "smb")
    error_message = "Expected the storage_virtual_machine_ids output to contain the smb SVM."
  }

  assert {
    condition     = contains(keys(output.volume_ids), "data")
    error_message = "Expected the volume_ids output to contain the data volume."
  }

  assert {
    condition     = aws_fsx_ontap_volume.this["data"].storage_virtual_machine_id == aws_fsx_ontap_storage_virtual_machine.this["smb"].id
    error_message = "Expected the data volume to be wired to the smb SVM's id via storage_virtual_machine_key."
  }

  assert {
    condition     = aws_fsx_ontap_storage_virtual_machine.this["smb"].file_system_id == aws_fsx_ontap_file_system.this.id
    error_message = "Expected the smb SVM to be wired to the file system created by this module."
  }

  # Every SVM and volume output is keyed by the caller's logical name and carries the
  # corresponding resource attribute, so callers can index them by that same name.
  assert {
    condition     = output.storage_virtual_machine_arns["smb"] == aws_fsx_ontap_storage_virtual_machine.this["smb"].arn
    error_message = "Expected the storage_virtual_machine_arns output to expose the smb SVM's arn."
  }

  assert {
    condition     = output.storage_virtual_machine_uuids["smb"] == aws_fsx_ontap_storage_virtual_machine.this["smb"].uuid
    error_message = "Expected the storage_virtual_machine_uuids output to expose the smb SVM's uuid."
  }

  assert {
    condition     = output.storage_virtual_machine_endpoints["smb"] == aws_fsx_ontap_storage_virtual_machine.this["smb"].endpoints
    error_message = "Expected the storage_virtual_machine_endpoints output to expose the smb SVM's endpoints."
  }

  assert {
    condition     = output.storage_virtual_machine_ids["smb"] == aws_fsx_ontap_storage_virtual_machine.this["smb"].id
    error_message = "Expected the storage_virtual_machine_ids output to expose the smb SVM's id."
  }

  assert {
    condition     = output.volume_arns["data"] == aws_fsx_ontap_volume.this["data"].arn
    error_message = "Expected the volume_arns output to expose the data volume's arn."
  }

  assert {
    condition     = output.volume_uuids["data"] == aws_fsx_ontap_volume.this["data"].uuid
    error_message = "Expected the volume_uuids output to expose the data volume's uuid."
  }

  assert {
    condition     = output.volume_ids["data"] == aws_fsx_ontap_volume.this["data"].id
    error_message = "Expected the volume_ids output to expose the data volume's id."
  }

  assert {
    condition     = output.storage_virtual_machine_subtypes["smb"] == aws_fsx_ontap_storage_virtual_machine.this["smb"].subtype
    error_message = "Expected the storage_virtual_machine_subtypes output to expose the smb SVM's subtype."
  }

  assert {
    condition     = output.volume_flexcache_endpoint_types["data"] == aws_fsx_ontap_volume.this["data"].flexcache_endpoint_type
    error_message = "Expected the volume_flexcache_endpoint_types output to expose the data volume's flexcache_endpoint_type."
  }
}

run "region_flows_to_every_resource" {
  command = plan

  variables {
    region = "us-west-2"
    storage_virtual_machines = {
      smb = {
        svm_admin_password = "testpass" # gitleaks:allow
      }
    }
    volumes = {
      data = {
        storage_virtual_machine_key = "smb"
        junction_path               = "/data"
        size_in_megabytes           = 1024
      }
    }
  }

  assert {
    condition     = aws_fsx_ontap_file_system.this.region == "us-west-2"
    error_message = "Expected region to reach the file system resource."
  }

  assert {
    condition     = aws_fsx_ontap_storage_virtual_machine.this["smb"].region == "us-west-2"
    error_message = "Expected region to reach the storage_virtual_machine resource."
  }

  assert {
    condition     = aws_fsx_ontap_volume.this["data"].region == "us-west-2"
    error_message = "Expected region to reach the volume resource."
  }
}

run "volume_tags_merge_over_module_tags_for_that_volume_only" {
  command = plan

  variables {
    tags = {
      environment = "prod"
      tier        = "module"
    }
    storage_virtual_machines = {
      smb = {
        svm_admin_password = "testpass" # gitleaks:allow
      }
    }
    volumes = {
      data = {
        storage_virtual_machine_key = "smb"
        junction_path               = "/data"
        size_in_megabytes           = 1024
        tags = {
          backup-tier = "1"
          tier        = "volume"
        }
      }
      logs = {
        storage_virtual_machine_key = "smb"
        junction_path               = "/logs"
        size_in_megabytes           = 1024
      }
    }
  }

  assert {
    condition     = aws_fsx_ontap_volume.this["data"].tags["backup-tier"] == "1"
    error_message = "Expected the per-volume tag to reach the volume."
  }

  assert {
    condition     = aws_fsx_ontap_volume.this["data"].tags["tier"] == "volume"
    error_message = "Expected a per-volume tag to override the module tag with the same key."
  }

  assert {
    condition     = aws_fsx_ontap_volume.this["data"].tags["environment"] == "prod"
    error_message = "Expected module tags to still reach a volume with its own tags."
  }

  assert {
    condition     = !contains(keys(aws_fsx_ontap_volume.this["logs"].tags), "backup-tier")
    error_message = "Expected per-volume tags to stay off other volumes."
  }

  assert {
    condition     = !contains(keys(aws_fsx_ontap_storage_virtual_machine.this["smb"].tags), "backup-tier")
    error_message = "Expected per-volume tags to stay off the SVM."
  }
}

# Do NOT weaken these assertions to force a pass. If a run block fails, treat it as a
# signal that the wiring between this module and its kms child module (or the SVM/volume
# resources) has a bug, and fix the root cause in main.tf, then re-run `tofu test` until it
# passes for the right reason.
