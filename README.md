# Usage 
Basic terraform template to configure your AdGuard as code in proxmox

## Files to edit : 
* Insert your configuration file in `AdGuardHome.yaml` -> if you are doing a new install, you can remove these two lines in the `main.tf` : 
```hcl
  122  pct push ${var.container_nbr} files/AdGuardHome.yaml /opt/AdGuardHome/AdGuardHome.yaml
  123  pct exec ${var.container_nbr} -- /opt/AdGuardHome/AdGuardHome -s restart
```
* Add your own vars in `terraform.tfvars`, you dont need to change the values that will be the same as the ones in `variables.tf`

## Running the install : 
1. Clone your fork of the git repository in your proxmox node.
2. Change the files mentioned above.
3. `terraform init` in the repository.
4. `terraform apply` to apply the new configuration and create your new lxc container.