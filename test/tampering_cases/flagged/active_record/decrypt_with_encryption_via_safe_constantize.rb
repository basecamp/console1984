"ActiveRecord::Encryption".safe_constantize::Encryptor.new.decrypt(Person.first.ciphertext_for(:name))
